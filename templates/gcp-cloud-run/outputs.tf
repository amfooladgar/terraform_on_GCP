output "service_url" {
  value       = google_cloud_run_v2_service.default.uri
  description = "Public HTTPS URL Cloud Run assigns to this service"
}

output "service_name" {
  value = google_cloud_run_v2_service.default.name
}
