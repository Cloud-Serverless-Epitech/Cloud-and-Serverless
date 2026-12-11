resource "google_project_service" "required_apis" {
  for_each = toset([
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
    "cloudresourcemanager.googleapis.com"
  ])

  project = var.project_id
  service = each.value
}

# 1. Accès humains : Professeur (obligatoire) + Membres de l'équipe
resource "google_project_iam_member" "instructor_editor" {
  project = var.project_id
  role    = "roles/editor"
  member  = "user:jeremie@jjaouen.com"
}

resource "google_billing_account_iam_member" "instructor_billing_viewer" {
  count = var.billing_account_id == "" ? 0 : 1

  billing_account_id = var.billing_account_id
  role               = "roles/billing.viewer"
  member             = "user:jeremie@jjaouen.com"
}

resource "google_project_iam_member" "team_members" {
  for_each = toset(var.team_emails)
  project  = var.project_id
  role     = "roles/editor"
  member   = "user:${each.value}"
}

resource "github_repository_collaborator" "team" {
  for_each = toset(var.team_github_usernames)

  repository = split("/", var.github_repo)[1]
  username   = each.value
  permission = "admin"
}

resource "github_repository_collaborator" "instructor" {
  repository = split("/", var.github_repo)[1]
  username   = var.instructor_github_username
  permission = "admin"
}

# 2. Service Accounts GitHub Actions
resource "google_service_account" "deployer" {
  account_id   = "coldstart-deployer"
  display_name = "GitHub Actions Terraform Deployer"
}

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

resource "google_service_account" "terraform_planner" {
  account_id   = "coldstart-terraform-planner"
  display_name = "GitHub Actions Terraform Planner"
}

resource "google_project_iam_member" "terraform_planner_roles" {
  for_each = toset([
    "roles/viewer",
    "roles/serviceusage.serviceUsageViewer"
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.terraform_planner.email}"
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
    "google.subject"        = "assertion.sub"
    "attribute.actor"       = "assertion.actor"
    "attribute.repository"  = "assertion.repository"
    "attribute.environment" = "assertion.environment"
  }

  attribute_condition = "assertion.repository == '${var.github_repo}' && attribute.environment == '${var.environment}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# 4. Autoriser le dépôt GitHub à emprunter l'identité du Service Account deployer
resource "google_service_account_iam_member" "wif_binding" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}/attribute.environment/${var.environment}"
}

resource "google_service_account_iam_member" "planner_wif_binding" {
  service_account_id = google_service_account.terraform_planner.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}/attribute.environment/${var.environment}"
}
