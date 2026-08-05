output "email" {
  value       = google_service_account.default.email
  description = "Full service account email — used as the `member` value elsewhere, e.g. \"serviceAccount:<this>\""
}

output "id" {
  value = google_service_account.default.id
}

output "name" {
  value = google_service_account.default.name
}
