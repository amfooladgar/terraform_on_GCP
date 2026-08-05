output "cluster_name" {
  value = google_container_cluster.primary.name
}

output "cluster_endpoint" {
  value       = google_container_cluster.primary.endpoint
  description = "Private control-plane endpoint IP — reachable only from authorized networks / inside the VPC"
  sensitive   = true
}

output "network_id" {
  value = google_compute_network.vpc.id
}

output "subnet_id" {
  value = google_compute_subnetwork.subnet.id
}

output "workload_identity_pool" {
  value       = google_container_cluster.primary.workload_identity_config[0].workload_pool
  description = "Pass to a google_service_account_iam_member's member as \"serviceAccount:<this>[NAMESPACE/KSA_NAME]\" to bind a Kubernetes service account to a GCP one"
}
