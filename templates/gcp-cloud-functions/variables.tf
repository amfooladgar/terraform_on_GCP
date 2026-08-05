variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "function_name" {
  type    = string
  default = "sample-function"
}

variable "source_bucket_name" {
  type        = string
  default     = "your-gcp-project-id-functions-source"
  description = "Must be globally unique across all of GCS — see use-cases/gke-artifact-registry/variables.tf's state_bucket comment for the same constraint"
}

variable "source_dir" {
  type    = string
  default = "./src"
}

variable "runtime" {
  type    = string
  default = "python312"
}

variable "entry_point" {
  type        = string
  default     = "hello"
  description = "Must match the function name in source_dir (see src/main.py)"
}

variable "memory" {
  type    = string
  default = "256M"
}

variable "timeout_seconds" {
  type    = number
  default = 60
}

variable "max_instances" {
  type        = number
  default     = 10
  description = "Cost ceiling, same rationale as templates/gcp-cloud-run"
}

variable "environment_variables" {
  type    = map(string)
  default = {}
}

variable "allow_unauthenticated" {
  type    = bool
  default = false
}
