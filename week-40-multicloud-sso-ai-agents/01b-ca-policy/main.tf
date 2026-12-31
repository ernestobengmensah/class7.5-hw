# Group ID comes from 01's outputs (read from its local state file).
data "terraform_remote_state" "users" {
  backend = "local"
  config = {
    path = "../01-user-mfa/terraform.tfstate"
  }
}

# Read-only: is security defaults on? CA policies cannot be created while it is.
data "msgraph_resource" "security_defaults" {
  url = "policies/identitySecurityDefaultsEnforcementPolicy"
  response_export_values = {
    enabled = "isEnabled"
  }
}

locals {
  group_object_id           = data.terraform_remote_state.users.outputs.group_object_id
  security_defaults_enabled = data.msgraph_resource.security_defaults.output.enabled
}

############################################
# Policy 1: MFA for SEIR_MultiCloud_Users (homework users) only
############################################

resource "azuread_conditional_access_policy" "multicloud_mfa" {
  display_name = "SEIR - Require MFA - SEIR_MultiCloud_Users"
  state        = var.enforce_mfa ? "enabled" : "enabledForReportingButNotEnforced"

  conditions {
    client_app_types = ["all"]

    applications {
      included_applications = ["All"]
    }

    users {
      included_groups = [local.group_object_id]
      excluded_users  = values(var.excluded_admin_user_ids)
    }
  }

  grant_controls {
    operator          = "OR"
    built_in_controls = ["mfa"]
  }

  lifecycle {
    precondition {
      condition     = !local.security_defaults_enabled
      error_message = "Security defaults is ON. CA policies cannot be created until it is turned off. Not changed automatically: decide first (see notes.md)."
    }
  }
}

############################################
# Policy 2 (optional, off by default): MFA for admin roles.
# Replaces the admin protection security defaults gives.
############################################

resource "azuread_conditional_access_policy" "admin_mfa" {
  count = var.create_admin_mfa_policy ? 1 : 0

  display_name = "SEIR - Require MFA - Admin roles"
  state        = var.enforce_admin_mfa ? "enabled" : "enabledForReportingButNotEnforced"

  conditions {
    client_app_types = ["all"]

    applications {
      included_applications = ["All"]
    }

    users {
      included_roles = values(var.admin_role_template_ids)
      excluded_users = length(var.admin_policy_emergency_exclusions) > 0 ? values(var.admin_policy_emergency_exclusions) : null
    }
  }

  grant_controls {
    operator          = "OR"
    built_in_controls = ["mfa"]
  }

  lifecycle {
    precondition {
      condition     = !local.security_defaults_enabled
      error_message = "Security defaults is ON; CA policies cannot be created until it is turned off."
    }
  }
}
