locals {
  # ID-based GitHub OIDC subject (owner and repo IDs pinned), see 03-bam2-agents/notes.md "Subject fix".
  gh_subject = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}:environment:${var.github_environment}"
  gh_issuer  = "https://token.actions.githubusercontent.com"
}

data "azuread_client_config" "current" {}

# Read only: Terraform never manages the lab resource group.
data "azurerm_resource_group" "arc" {
  name = var.arc_rg_name
}

# App registration with NO password or certificate: keyless via the federated credential below.
resource "azuread_application" "agent" {
  display_name     = "seir-ai-agent-reader-${var.suffix}"
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]
}

resource "azuread_service_principal" "agent" {
  client_id = azuread_application.agent.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

resource "azuread_application_federated_identity_credential" "github" {
  application_id = azuread_application.agent.id
  display_name   = "github-${var.github_repo}-env-${var.github_environment}"
  description    = "GitHub Actions, owner+repo IDs pinned, environment ${var.github_environment} (main only + required reviewer)"
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = local.gh_issuer
  subject        = local.gh_subject
}

# Access goes through the group, never directly to the SP.
resource "azuread_group" "agents_ro" {
  display_name     = "SEIR_AI_Agents_ReadOnly-${var.suffix}"
  description      = "BAM3 -${var.suffix}: AI agent identities, read-only. Reader on ${var.arc_rg_name}."
  security_enabled = true
  owners           = [data.azuread_client_config.current.object_id]
}

resource "azuread_group_member" "agent" {
  group_object_id  = azuread_group.agents_ro.object_id
  member_object_id = azuread_service_principal.agent.object_id
}

resource "azurerm_role_assignment" "reader" {
  scope                = data.azurerm_resource_group.arc.id
  role_definition_name = "Reader"
  principal_id         = azuread_group.agents_ro.object_id
  principal_type       = "Group"
  description          = "BAM3 -${var.suffix} agent read-only"
}
