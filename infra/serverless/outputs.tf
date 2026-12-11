output "gateway_url" {
  description = "Base URL of the API Gateway (Discord endpoint: <url>/discord/interactions)"
  value       = "https://${google_api_gateway_gateway.gw.default_hostname}"
}

output "proxy_url" {
  description = "Cloud Run proxy URL (private, IAM-protected)"
  value       = google_cloud_run_v2_service.proxy.uri
}

output "worker_url" {
  description = "Cloud Run worker URL (private, IAM-protected)"
  value       = google_cloud_run_v2_service.worker.uri
}

output "commands_topic" {
  description = "Pub/Sub topic receiving commands"
  value       = google_pubsub_topic.commands.name
}

output "dlq_topic" {
  description = "Dead-letter topic"
  value       = google_pubsub_topic.dlq.name
}

output "secret_ids" {
  description = "Secret Manager secret IDs"
  value       = { for k, s in google_secret_manager_secret.secrets : k => s.secret_id }
}

output "firestore_database" {
  description = "Firestore database name"
  value       = google_firestore_database.main.name
}