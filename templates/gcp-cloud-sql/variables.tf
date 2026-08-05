variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "instance_name" {
  type    = string
  default = "sample-postgres"
}

variable "database_version" {
  type        = string
  default     = "POSTGRES_15"
  description = "e.g. POSTGRES_15, MYSQL_8_0"
}

variable "tier" {
  type        = string
  default     = "db-f1-micro"
  description = "Machine tier — db-f1-micro/db-g1-small for dev, db-custom-N-MEMORY for production dedicated-core instances"
}

variable "database_name" {
  type    = string
  default = "app"
}

variable "db_user" {
  type    = string
  default = "app_user"
}

variable "authorized_networks" {
  type = list(object({
    name = string
    cidr = string
  }))
  default     = []
  description = "CIDR ranges allowed to connect over the public IP. Leave empty and use Cloud SQL Auth Proxy or a private VPC connection instead where possible."
}
