output "bucket_name" {
  value = google_storage_bucket.nice_list.name
}

output "sign_in_url" {
  description = "Workforce sign-in link for the Google Cloud console."
  value       = "https://auth.cloud.google/signin/${local.provider_path}?continueUrl=https://console.cloud.google/"
}

output "bucket_url" {
  description = "Open after signing in with sign_in_url."
  value       = "https://console.cloud.google/storage/browser/${google_storage_bucket.nice_list.name}?project=${var.project_id}"
}

output "father_christmas_upn" {
  value = azuread_user.father_christmas.user_principal_name
}

output "father_christmas_first_password" {
  description = "One-time password. Read with: terraform output -raw father_christmas_first_password"
  value       = random_password.father_christmas.result
  sensitive   = true
}
