############################################
# Users (one per entry in var.users)
############################################

resource "random_password" "initial" {
  for_each = var.users

  length           = 20
  special          = true
  override_special = "!#%*-_=+?"
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "azuread_user" "homework" {
  for_each = var.users

  user_principal_name = "${each.key}@${var.upn_domain}"
  mail_nickname       = each.key
  display_name        = each.value.display_name
  given_name          = each.value.given_name
  surname             = each.value.surname
  job_title           = each.value.job_title
  usage_location      = var.usage_location
  account_enabled     = true

  password              = random_password.initial[each.key].result
  force_password_change = true

  lifecycle {
    # After first sign-in the user sets their own password; don't fight it.
    ignore_changes = [password, force_password_change]
  }
}

############################################
# Access group: single source of access (GCP now, AWS later)
############################################

resource "azuread_group" "multicloud" {
  display_name            = var.group_name
  description             = "SEIR homework: members may RDP to the GCP Arc server (and AWS later). MFA enforced by CA."
  security_enabled        = true
  mail_enabled            = false
  prevent_duplicate_names = true

  # Membership is managed with azuread_group_member so adding a user
  # shows up in a plan as exactly one new membership.
  lifecycle {
    ignore_changes = [members]
  }
}

resource "azuread_group_member" "multicloud" {
  # Only users with access = true are members; the user object itself stays.
  for_each = { for k, u in azuread_user.homework : k => u if var.users[k].access }

  group_object_id  = azuread_group.multicloud.object_id
  member_object_id = each.value.object_id
}

############################################
# Group-based P2 licence (azuread has no resource for this)
############################################

resource "msgraph_resource_action" "group_license" {
  count = var.assign_group_license ? 1 : 0

  resource_url = "groups/${azuread_group.multicloud.object_id}"
  action       = "assignLicense"
  method       = "POST"

  body = {
    addLicenses = [
      {
        skuId         = var.license_sku_id
        disabledPlans = []
      }
    ]
    removeLicenses = []
  }
}

############################################
# Authorization: login to the GCP server through Azure Arc
############################################

resource "azurerm_role_assignment" "vm_user_login" {
  scope                = var.arc_machine_id
  role_definition_name = "Virtual Machine User Login"
  principal_id         = azuread_group.multicloud.object_id
  principal_type       = "Group"
  description          = "SEIR homework: SEIR_MultiCloud_Users may sign in to seir-crosscloud-01"
}
