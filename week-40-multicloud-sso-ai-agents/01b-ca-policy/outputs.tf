output "security_defaults_enabled" {
  description = "Read-only check. Must be false before any CA policy can exist."
  value       = local.security_defaults_enabled
}

output "multicloud_mfa_policy" {
  value = {
    id    = azuread_conditional_access_policy.multicloud_mfa.id
    state = azuread_conditional_access_policy.multicloud_mfa.state
  }
}

output "admin_mfa_policy" {
  value = var.create_admin_mfa_policy ? {
    id    = azuread_conditional_access_policy.admin_mfa[0].id
    state = azuread_conditional_access_policy.admin_mfa[0].state
  } : null
}
