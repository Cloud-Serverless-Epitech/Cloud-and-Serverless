variable "project_id" {
  type        = string
  description = "GCP project ID"
}

variable "region" {
  type        = string
  description = "GCP region"
}

variable "name" {
  type        = string
  description = "Prefix for resource names, e.g. coldstart-dev"
}

variable "subnet_cidr" {
  type        = string
  description = "Primary range of the GKE subnet (node IPs)"
}

variable "pods_cidr" {
  type        = string
  description = "Secondary range for GKE pods"
}

variable "services_cidr" {
  type        = string
  description = "Secondary range for GKE services"
}
