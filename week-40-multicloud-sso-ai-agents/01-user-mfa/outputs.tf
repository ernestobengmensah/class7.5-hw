output "group_object_id" {
  description = "Object ID of SEIR_MultiCloud_Users. 05-aws-extension reads this."
  value       = azuread_group.multicloud.object_id
}

output "group_name" {
  value = azuread_group.multicloud.display_name
}

output "users" {
  description = "UPN and object ID per homework user."
  value = {
    for k, u in azuread_user.homework : k => {
      upn       = u.user_principal_name
      object_id = u.object_id
    }
  }
}

output "vm_login_role_assignment_id" {
  value = azurerm_role_assignment.vm_user_login.id
}

output "initial_passwords" {
  description = "One-time passwords (user must change at first sign-in). Read with: terraform output -json initial_passwords"
  value       = { for k, p in random_password.initial : k => p.result }
  sensitive   = true
}
