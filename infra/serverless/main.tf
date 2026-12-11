locals {
  prefix = "pixel-${var.env}"
}

# ---------- APIs ----------
resource "google_project_service" "apis" {
  for_each = toset([
    "run.googleapis.com",
    "pubsub.googleapis.com",
    "firestore.googleapis.com",
    "secretmanager.googleapis.com",
    "apigateway.googleapis.com",
    "servicemanagement.googleapis.com",
    "servicecontrol.googleapis.com",
    "iam.googleapis.com",
    "logging.googleapis.com",
    "cloudtrace.googleapis.com",
  ])
  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# ---------- Firestore ----------
resource "google_firestore_database" "main" {
  project         = var.project_id
  name            = "(default)"
  location_id     = var.firestore_location
  type            = "FIRESTORE_NATIVE"
  deletion_policy = "DELETE" # disposable: destroy must remove everything
  depends_on      = [google_project_service.apis]
}

# ---------- Service accounts (one per component, least privilege) ----------
resource "google_service_account" "proxy" {
  project      = var.project_id
  account_id   = "${local.prefix}-proxy"
  display_name = "Discord/API proxy"
}

resource "google_service_account" "worker" {
  project      = var.project_id
  account_id   = "${local.prefix}-worker"
  display_name = "Pixel worker"
}

resource "google_service_account" "gateway" {
  project      = var.project_id
  account_id   = "${local.prefix}-gateway"
  display_name = "API Gateway to Cloud Run"
}

resource "google_service_account" "pubsub_push" {
  project      = var.project_id
  account_id   = "${local.prefix}-push"
  display_name = "Pub/Sub push to worker"
}

# ---------- Secret Manager (containers only, no values in code) ----------
resource "google_secret_manager_secret" "secrets" {
  for_each  = toset(var.secret_names)
  project   = var.project_id
  secret_id = "${local.prefix}-${each.value}"
  replication {
    auto {}
  }
  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_iam_member" "proxy_pubkey" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.secrets["discord-public-key"].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.proxy.email}"
}

resource "google_secret_manager_secret_iam_member" "worker_token" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.secrets["discord-bot-token"].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.worker.email}"
}

# ---------- Pub/Sub ----------
resource "google_pubsub_topic" "commands" {
  project    = var.project_id
  name       = "${local.prefix}-discord-commands"
  depends_on = [google_project_service.apis]
}

resource "google_pubsub_topic" "dlq" {
  project = var.project_id
  name    = "${local.prefix}-commands-dlq"
}

resource "google_pubsub_subscription" "dlq_pull" {
  project = var.project_id
  name    = "${local.prefix}-commands-dlq-sub"
  topic   = google_pubsub_topic.dlq.id
}

resource "google_pubsub_topic_iam_member" "proxy_publish" {
  project = var.project_id
  topic   = google_pubsub_topic.commands.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.proxy.email}"
}

# ---------- Cloud Run: proxy ----------
resource "google_cloud_run_v2_service" "proxy" {
  project             = var.project_id
  name                = "${local.prefix}-proxy"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  template {
    service_account = google_service_account.proxy.email
    scaling {
      max_instance_count = var.max_instances
    }
    containers {
      image = var.proxy_image
      env {
        name  = "PROJECT_ID"
        value = var.project_id
      }
      env {
        name  = "TOPIC"
        value = google_pubsub_topic.commands.name
      }
      env {
        name = "DISCORD_PUBLIC_KEY"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.secrets["discord-public-key"].secret_id
            version = "latest"
          }
        }
      }
    }
  }
  depends_on = [google_secret_manager_secret_iam_member.proxy_pubkey]
}

# ---------- Cloud Run: worker ----------
resource "google_cloud_run_v2_service" "worker" {
  project             = var.project_id
  name                = "${local.prefix}-worker"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  template {
    service_account = google_service_account.worker.email
    scaling {
      max_instance_count = var.max_instances
    }
    containers {
      image = var.worker_image
      env {
        name  = "PROJECT_ID"
        value = var.project_id
      }
      env {
        name = "DISCORD_BOT_TOKEN"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.secrets["discord-bot-token"].secret_id
            version = "latest"
          }
        }
      }
    }
  }
  depends_on = [google_secret_manager_secret_iam_member.worker_token]
}

# Worker: Firestore access, logs and traces
resource "google_project_iam_member" "worker_roles" {
  for_each = toset(["roles/datastore.user", "roles/logging.logWriter", "roles/cloudtrace.agent"])
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.worker.email}"
}

# Proxy: logs and traces
resource "google_project_iam_member" "proxy_roles" {
  for_each = toset(["roles/logging.logWriter", "roles/cloudtrace.agent"])
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.proxy.email}"
}

# No allUsers: only the gateway can invoke the proxy
resource "google_cloud_run_v2_service_iam_member" "gateway_invokes_proxy" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.proxy.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.gateway.email}"
}

# Only the Pub/Sub push identity can invoke the worker
resource "google_cloud_run_v2_service_iam_member" "push_invokes_worker" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.worker.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.pubsub_push.email}"
}

resource "google_pubsub_subscription" "worker_push" {
  project = var.project_id
  name    = "${local.prefix}-worker-push"
  topic   = google_pubsub_topic.commands.id

  ack_deadline_seconds = 60
  push_config {
    push_endpoint = "${google_cloud_run_v2_service.worker.uri}/pubsub"
    oidc_token {
      service_account_email = google_service_account.pubsub_push.email
      audience              = google_cloud_run_v2_service.worker.uri
    }
  }
  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dlq.id
    max_delivery_attempts = 5
  }
  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "300s"
  }
}

# Pub/Sub service agent must publish to the DLQ and ack the subscription
data "google_project" "this" {
  project_id = var.project_id
}

locals {
  pubsub_agent = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

resource "google_pubsub_topic_iam_member" "dlq_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.dlq.name
  role    = "roles/pubsub.publisher"
  member  = local.pubsub_agent
}

resource "google_pubsub_subscription_iam_member" "dlq_subscriber" {
  project      = var.project_id
  subscription = google_pubsub_subscription.worker_push.name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_agent
}

# ---------- API Gateway ----------
resource "google_api_gateway_api" "api" {
  provider     = google-beta
  project      = var.project_id
  api_id       = "${local.prefix}-api"
  display_name = "Pixel canvas API (${var.env})"
  depends_on   = [google_project_service.apis]
}

resource "google_api_gateway_api_config" "cfg" {
  provider             = google-beta
  project              = var.project_id
  api                  = google_api_gateway_api.api.api_id
  api_config_id_prefix = "${local.prefix}-cfg-"

  gateway_config {
    backend_config {
      google_service_account = google_service_account.gateway.email
    }
  }

  openapi_documents {
    document {
      path = "openapi.yaml"
      contents = base64encode(templatefile("${path.module}/openapi.yaml.tpl", {
        proxy_url = google_cloud_run_v2_service.proxy.uri
        title     = "${local.prefix}-api"
      }))
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_api_gateway_gateway" "gw" {
  provider   = google-beta
  project    = var.project_id
  region     = var.region
  api_config = google_api_gateway_api_config.cfg.id
  gateway_id = "${local.prefix}-gw"
}