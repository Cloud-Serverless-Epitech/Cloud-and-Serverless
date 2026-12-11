variable "project_id" {
  type        = string
  description = "GCP project ID (dev or prd)"
}

variable "region" {
  type        = string
  description = "Region for all resources"
  default     = "europe-west1"
}

variable "env" {
  type        = string
  description = "Environment name (dev | prd)"
  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be either dev or prd."
  }
}

variable "firestore_location" {
  type        = string
  description = "Firestore multi-region or region location"
  default     = "eur3"
}

variable "proxy_image" {
  type        = string
  description = "Container image of the proxy (Ed25519 validation + publish)"
  default     = "us-docker.pkg.dev/cloudrun/container/hello"
}

variable "worker_image" {
  type        = string
  description = "Container image of the worker (Pub/Sub consumer)"
  default     = "us-docker.pkg.dev/cloudrun/container/hello"
}

variable "max_instances" {
  type        = number
  description = "Max Cloud Run instances per service (cost safeguard)"
  default     = 10
}

variable "secret_names" {
  type        = list(string)
  description = "Secret containers to create (values are added outside Terraform)"
  default     = ["discord-public-key", "discord-bot-token"]
}