############################################
# seir-terraform-ca: PRIVILEGED automation identity
#
# Exists only because the Azure CLI token cannot carry
# Policy.ReadWrite.ConditionalAccess. 01b-ca-policy signs in as this app.
# No credential is created here: the operator creates a 1-day client secret
# by hand, uses it for one apply, then deletes it.
# Planned move: GitHub Actions OIDC federated credential (no secret) once the
# personal repo exists.
############################################

data "azuread_client_config" "current" {}

data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

locals {
  # Application permissions, least needed to manage CA policies with azuread:
  # write CA, read policies (incl. security defaults), resolve app/group IDs.
  ca_automation_roles = [
    "Policy.ReadWrite.ConditionalAccess",
    "Policy.Read.All",
    "Application.Read.All",
    "Group.Read.All",
  ]
}

resource "azuread_application" "ca_automation" {
  display_name     = "seir-terraform-ca"
  description      = "SEIR homework: privileged automation identity that manages Conditional Access via Terraform (01b-ca-policy). Short-lived secrets only; moving to GitHub OIDC."
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]
  notes            = "Privileged. Delete any client secret right after use."

  required_resource_access {
    resource_app_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]

    dynamic "resource_access" {
      for_each = local.ca_automation_roles
      content {
        id   = data.azuread_service_principal.msgraph.app_role_ids[resource_access.value]
        type = "Role"
      }
    }
  }

  # Secrets are added/removed by the operator outside Terraform.
  lifecycle {
    ignore_changes = [password]
  }
}

resource "azuread_service_principal" "ca_automation" {
  client_id                    = azuread_application.ca_automation.client_id
  app_role_assignment_required = true
  owners                       = [data.azuread_client_config.current.object_id]
  notes                        = "Privileged automation identity (Conditional Access)."
}

# Admin consent for exactly the roles above.
resource "azuread_app_role_assignment" "ca_automation" {
  for_each = toset(local.ca_automation_roles)

  app_role_id         = data.azuread_service_principal.msgraph.app_role_ids[each.value]
  principal_object_id = azuread_service_principal.ca_automation.object_id
  resource_object_id  = data.azuread_service_principal.msgraph.object_id
}

output "ca_automation_client_id" {
  description = "Client ID used by 01b-ca-policy (not a secret)."
  value       = azuread_application.ca_automation.client_id
}

output "ca_automation_application_object_id" {
  description = "Object ID of the app registration (for az ad app credential commands)."
  value       = azuread_application.ca_automation.object_id
}
