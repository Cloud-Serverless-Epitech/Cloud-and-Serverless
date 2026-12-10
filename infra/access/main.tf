# 1. Accès humains : Professeur (obligatoire) + Membres de l'équipe
resource "google_project_iam_member" "instructor_editor" {
  project = var.project_id
  role    = "roles/editor"
  member  = "user:jeremie@jjaouen.com"
}

resource "google_project_iam_member" "team_members" {
  for_each = toset(var.team_emails)
  project  = var.project_id
  role     = "roles/editor"
  member   = "user:${each.value}"
}

# 2. Service Account utilisé par GitHub Actions pour déployer l'infra
resource "google_service_account" "deployer" {
  account_id   = "coldstart-deployer"
  display_name = "GitHub Actions Terraform Deployer"
}

# Droits du deployer pour créer réseau, GKE, IAM, Pub/Sub, Cloud Run, etc.
resource "google_project_iam_member" "deployer_roles" {
  for_each = toset([
    "roles/editor",
    "roles/iam.securityAdmin",
    "roles/resourcemanager.projectIamAdmin",
    "roles/secretmanager.admin"
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.deployer.email}"
}

# 3. Workload Identity Pool & Provider OIDC pour GitHub
resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github-actions-pool"
  display_name              = "GitHub Actions Pool"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub OIDC Provider"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.repository" = "assertion.repository"
  }

  # Sécurité : interdit tout autre dépôt GitHub d'utiliser ce pool
  attribute_condition = "assertion.repository == '${var.github_repo}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# 4. Autoriser le dépôt GitHub à emprunter l'identité du Service Account deployer
resource "google_service_account_iam_member" "wif_binding" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}
