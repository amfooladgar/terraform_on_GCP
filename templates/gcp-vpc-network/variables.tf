variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "network_name" {
  type        = string
  default     = "custom-vpc"
  description = "Name of the VPC network"
}

variable "subnet_name" {
  type        = string
  default     = "custom-subnet"
  description = "Name of the regional subnet"
}

variable "subnet_cidr" {
  type        = string
  default     = "10.0.0.0/24"
  description = "CIDR range for the subnet — size for your expected resource count; GCP subnet ranges cannot overlap other subnets in the same network"
}
