output "function_uri" {
  value       = google_cloudfunctions2_function.default.service_config[0].uri
  description = "HTTPS URL to invoke this function"
}

output "function_name" {
  value = google_cloudfunctions2_function.default.name
}
