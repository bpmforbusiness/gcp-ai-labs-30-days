output "instance_name" {
  value       = google_cloud_run_v2_instance.hermes.name
  description = "Cloud Run Instance name"
}

output "region" {
  value       = var.region
  description = "Region the instance lives in"
}

output "storage_bucket" {
  value       = google_storage_bucket.hermes_state.name
  description = "Bucket mounted at /opt/data (Hermes HOME)"
}

output "dashboard_session_token" {
  value       = random_password.dashboard_token.result
  sensitive   = true
  description = "Token the dashboard accepts. Read with: terraform output -raw dashboard_session_token"
}

output "telegram_enabled" {
  # local.use_telegram reads a sensitive variable, so the boolean inherits
  # sensitivity; it is not itself a secret, so strip that explicitly.
  value       = nonsensitive(local.use_telegram)
  description = "Whether the Telegram channel was wired up"
}

output "ssh_command" {
  value       = "gcloud beta run instances ssh ${google_cloud_run_v2_instance.hermes.name} --region=${var.region}"
  description = "Open an interactive shell on the running instance"
}

output "logs_command" {
  value       = "gcloud beta run instances logs read ${google_cloud_run_v2_instance.hermes.name} --region ${var.region} --limit 50"
  description = "Read recent container logs"
}
