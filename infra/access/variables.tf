variable "project_id" {
  type        = string
  description = "GCP Project ID"
}

variable "region" {
  type        = string
  description = "GCP Region"
}

variable "github_repo" {
  type        = string
  description = "GitHub repository in format owner/repo"
}

variable "github_owner" {
  type        = string
  description = "GitHub organization or user that owns the repository"
}

variable "team_github_usernames" {
  type        = list(string)
  description = "GitHub usernames of the team members"
}

variable "instructor_github_username" {
  type        = string
  description = "GitHub username of the instructor"
}

variable "manage_github_collaborators" {
  type        = bool
  description = "Whether this environment's state manages repository collaborators"
}

variable "terraform_state_bucket" {
  type        = string
  description = "GCS bucket used for this environment's Terraform state"
}

variable "team_emails" {
  type        = list(string)
  description = "Google account emails of the 3 team members"
}

variable "environment" {
  type        = string
  description = "GitHub Actions environment"

  validation {
    condition     = contains(["dev", "prd"], var.environment)
    error_message = "environment must be dev or prd."
  }
}
