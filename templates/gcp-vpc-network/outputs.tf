output "network_id" {
  value       = google_compute_network.vpc.id
  description = "Full resource ID, used by other resources (e.g. a GKE cluster's `network` argument) to attach to this VPC"
}

output "network_name" {
  value = google_compute_network.vpc.name
}

output "subnet_id" {
  value       = google_compute_subnetwork.subnet.id
  description = "Full resource ID, used by other resources' `subnetwork` argument"
}

output "subnet_name" {
  value = google_compute_subnetwork.subnet.name
}

output "subnet_cidr" {
  value = google_compute_subnetwork.subnet.ip_cidr_range
}
