# The 5 values for the seir-ai-agent-tf environment secrets (same names as seir-ai-agent).
# Read one at a time with: terraform output -raw <name>   (never paste into notes or screenshots)

output "azure_client_id" {
  description = "Secret AZURE_CLIENT_ID"
  value       = azuread_application.agent.client_id
  sensitive   = true
}

output "azure_tenant_id" {
  description = "Secret AZURE_TENANT_ID"
  value       = var.tenant_id
  sensitive   = true
}

output "azure_subscription_id" {
  description = "Secret AZURE_SUBSCRIPTION_ID"
  value       = var.subscription_id
  sensitive   = true
}

output "gcp_wif_provider" {
  description = "Secret GCP_WIF_PROVIDER (full provider resource name)"
  value       = google_iam_workload_identity_pool_provider.github.name
  sensitive   = true
}

output "gcp_sa_email" {
  description = "Secret GCP_SA_EMAIL"
  value       = google_service_account.agent.email
  sensitive   = true
}
