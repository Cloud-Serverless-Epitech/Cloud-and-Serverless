output "vpc_id" {
  value       = google_compute_network.main.id
  description = "ID of the VPC"
}

output "subnet_id" {
  value       = google_compute_subnetwork.gke.id
  description = "ID of the GKE subnet"
}
