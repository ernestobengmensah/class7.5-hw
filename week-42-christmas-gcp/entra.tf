############################################
# App: "Santas Sleigh to GCP" (no client secret)
############################################

data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

locals {
  sign_in_scopes = ["openid", "profile", "email"]

  # Built from plain IDs, not the GCP resources, to avoid a dependency cycle.
  provider_path = "locations/global/workforcePools/${var.pool_id}/providers/${var.provider_id}"
}

resource "azuread_application" "sleigh" {
  display_name     = "Santas Sleigh to GCP"
  description      = "Week 42 homework: signs Entra users in to Google Cloud through a workforce identity pool. ID token flow, no secret."
  sign_in_audience = "AzureADMyOrg"

  # Only groups assigned to this app go in the token, not every group of the user.
  group_membership_claims = ["ApplicationGroup"]

  web {
    redirect_uris = ["https://auth.cloud.google/signin-callback/${local.provider_path}"]

    implicit_grant {
      id_token_issuance_enabled     = true
      access_token_issuance_enabled = false
    }
  }

  required_resource_access {
    resource_app_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]

    dynamic "resource_access" {
      for_each = local.sign_in_scopes
      content {
        id   = data.azuread_service_principal.msgraph.oauth2_permission_scope_ids[resource_access.value]
        type = "Scope"
      }
    }
  }
}

resource "azuread_service_principal" "sleigh" {
  client_id                    = azuread_application.sleigh.client_id
  app_role_assignment_required = true

  feature_tags {
    enterprise = true
  }
}

# Users can't consent for themselves when assignment is required.
resource "azuread_service_principal_delegated_permission_grant" "sign_in" {
  service_principal_object_id          = azuread_service_principal.sleigh.object_id
  resource_service_principal_object_id = data.azuread_service_principal.msgraph.object_id
  claim_values                         = local.sign_in_scopes
}

############################################
# The Nice List: the only group that may use the app
############################################

resource "azuread_group" "nice_list" {
  display_name            = "SEIR_Nice_List"
  description             = "Week 42 homework: members may sign in to GCP through Santas Sleigh and read the Christmas card."
  security_enabled        = true
  mail_enabled            = false
  prevent_duplicate_names = true

  lifecycle {
    ignore_changes = [members]
  }
}

resource "azuread_app_role_assignment" "nice_list" {
  app_role_id         = "00000000-0000-0000-0000-000000000000" # default access
  principal_object_id = azuread_group.nice_list.object_id
  resource_object_id  = azuread_service_principal.sleigh.object_id
}

############################################
# The user
############################################

resource "random_password" "father_christmas" {
  length           = 20
  special          = true
  override_special = "!#%*-_=+?"
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "azuread_user" "father_christmas" {
  user_principal_name = "father.christmas@${var.upn_domain}"
  mail_nickname       = "father.christmas"
  display_name        = "Father Christmas"
  given_name          = "Father"
  surname             = "Christmas"
  usage_location      = "GB"

  password              = random_password.father_christmas.result
  force_password_change = true

  lifecycle {
    # The user sets their own password at first sign-in; don't fight it.
    ignore_changes = [password, force_password_change]
  }
}

resource "azuread_group_member" "nice_list" {
  group_object_id  = azuread_group.nice_list.object_id
  member_object_id = azuread_user.father_christmas.object_id
}

# Existing week-40 group: read only here, we add one member and nothing else.
# It brings the MFA policy and the P2 licence.
data "azuread_group" "mfa" {
  display_name     = var.mfa_group_name
  security_enabled = true
}

resource "azuread_group_member" "mfa" {
  group_object_id  = data.azuread_group.mfa.object_id
  member_object_id = azuread_user.father_christmas.object_id
}
