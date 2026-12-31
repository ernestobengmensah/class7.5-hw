variable "tenant_id" {
  type = string
}

variable "excluded_admin_user_ids" {
  description = "Object IDs of all Global Admins, excluded from the homework-user policy (belt and braces)."
  type        = map(string)
}

variable "enforce_mfa" {
  description = "false = report-only (start here). Set true only after the sign-in logs have been reviewed."
  type        = bool
  default     = false
}

# ---- Second policy: MFA for admin roles (replacement for security defaults) ----

variable "create_admin_mfa_policy" {
  description = "Create the admin-roles MFA policy. Off until approved."
  type        = bool
  default     = false
}

variable "enforce_admin_mfa" {
  description = "false = report-only. Enforce only after checking no admin gets locked out."
  type        = bool
  default     = false
}

variable "admin_policy_emergency_exclusions" {
  description = "Emergency-access (break-glass) accounts excluded from the admin policy."
  type        = map(string)
  default     = {}
}

variable "admin_role_template_ids" {
  description = "Privileged roles that security defaults protects with MFA."
  type        = map(string)
  default = {
    global_administrator             = "62e90394-69f5-4237-9190-012177145e10"
    privileged_role_administrator    = "e8611ab8-c189-46e8-94e1-60213ab1f814"
    privileged_authentication_admin  = "7be44c8a-adaf-4e2a-84d6-ab2649e08a13"
    security_administrator           = "194ae4cb-b126-40b2-bd5b-6091b380977d"
    conditional_access_administrator = "b1be1c3e-b65d-4f19-8427-f6fa0d97feb9"
    application_administrator        = "9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c3"
    cloud_application_administrator  = "158c047a-c907-4556-b7ef-446551a6b5f7"
    authentication_administrator     = "c4e39bd9-1100-46d3-8c65-fb160da0071f"
    user_administrator               = "fe930be7-5e62-47db-91af-98c3a49a38b1"
    helpdesk_administrator           = "729827e3-9c14-49f7-bb1b-9608f156bbb8"
    password_administrator           = "966707d0-3269-4727-9be2-8c3a10f19b9d"
    billing_administrator            = "b0f54661-2d74-4c50-afa3-1ec803f12efe"
    exchange_administrator           = "29232cdf-9323-42fd-ade2-1d097af3e4de"
    sharepoint_administrator         = "f28a1f50-f6e7-4571-818b-6a12f2af6b6c"
  }
}
