variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "account_id" {
  type        = string
  default     = "sample-sa"
  description = "6-30 chars, lowercase letters/digits/hyphens — becomes part of the generated email"
}

variable "display_name" {
  type    = string
  default = "Sample Service Account"
}

variable "roles" {
  type        = list(string)
  default     = ["roles/logging.logWriter", "roles/monitoring.metricWriter"]
  description = "Project-level IAM roles to grant this service account"
}
