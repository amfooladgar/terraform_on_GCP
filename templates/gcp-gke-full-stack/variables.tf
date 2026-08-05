variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "network_name" {
  type    = string
  default = "gke-vpc"
}

variable "subnet_name" {
  type    = string
  default = "gke-subnet"
}

variable "subnet_cidr" {
  type    = string
  default = "10.0.0.0/20"
}

variable "pods_cidr" {
  type        = string
  default     = "10.4.0.0/14"
  description = "Secondary range for pod IPs — size generously, pods scale fast"
}

variable "services_cidr" {
  type    = string
  default = "10.8.0.0/20"
}

variable "cluster_name" {
  type    = string
  default = "production-gke-cluster"
}

variable "master_ipv4_cidr_block" {
  type        = string
  default     = "172.16.0.0/28"
  description = "/28 range for the private control-plane endpoint — must not overlap the VPC's other ranges"
}

variable "master_authorized_networks" {
  type = list(object({
    name = string
    cidr = string
  }))
  default     = []
  description = "CIDR ranges allowed to reach the cluster's control-plane endpoint. Leave empty and you won't be able to kubectl in from outside the VPC until you add your own IP/range."
}

variable "machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "preemptible" {
  type        = bool
  default     = false
  description = "false by default here (unlike the learning use case) — a production template should not default to interruptible nodes"
}

variable "min_node_count" {
  type    = number
  default = 1
}

variable "max_node_count" {
  type    = number
  default = 5
}
