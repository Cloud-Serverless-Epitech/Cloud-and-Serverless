output "wif_provider" {
  value       = google_iam_workload_identity_pool_provider.github.name
  description = "Valeur à copier dans la variable GitHub WIF_PROVIDER"
}

output "deployer_sa" {
  value       = google_service_account.deployer.email
  description = "Valeur à copier dans la variable GitHub DEPLOYER_SA"
}

output "terraform_planner_sa" {
  value       = google_service_account.terraform_planner.email
  description = "SA read-only pour terraform plan"
}
