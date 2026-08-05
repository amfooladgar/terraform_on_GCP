output "instance_connection_name" {
  value       = google_sql_database_instance.default.connection_name
  description = "PROJECT:REGION:INSTANCE — the value the Cloud SQL Auth Proxy and most client libraries expect"
}

output "instance_public_ip" {
  value       = google_sql_database_instance.default.public_ip_address
  description = "Public IP, if ipv4_enabled — prefer connecting via the Auth Proxy or a private IP over using this directly"
}

output "database_name" {
  value = google_sql_database.default.name
}

output "db_user" {
  value = google_sql_user.default.name
}

output "db_password" {
  value       = random_password.db_password.result
  description = "Generated password — sensitive: still present in state (see docs/interview-prep/advanced-questions.md Q10), restrict state bucket IAM accordingly"
  sensitive   = true
}
