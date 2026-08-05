variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "service_name" {
  type    = string
  default = "sample-service"
}

variable "image" {
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello" # Google's public sample image; replace with your own
  description = "Full container image path to deploy"
}

variable "cpu" {
  type    = string
  default = "1"
}

variable "memory" {
  type    = string
  default = "512Mi"
}

variable "min_instances" {
  type        = number
  default     = 0
  description = "0 allows scale-to-zero (no idle cost, adds cold-start latency)"
}

variable "max_instances" {
  type        = number
  default     = 10
  description = "Hard ceiling on concurrent instances — caps worst-case cost from a traffic spike"
}

variable "allow_unauthenticated" {
  type        = bool
  default     = false
  description = "true grants public (allUsers) invoke access; false requires callers to present a valid IAM identity token"
}
