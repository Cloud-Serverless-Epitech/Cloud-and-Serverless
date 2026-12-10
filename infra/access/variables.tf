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

variable "team_emails" {
  type        = list(string)
  description = "Google account emails of the 3 team members"
}
