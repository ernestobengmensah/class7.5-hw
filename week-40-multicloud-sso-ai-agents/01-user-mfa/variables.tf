variable "tenant_id" {
  description = "Entra tenant ID."
  type        = string
}

variable "subscription_id" {
  description = "Azure subscription that holds the Arc machine."
  type        = string
}

variable "upn_domain" {
  description = "Verified custom domain for new users."
  type        = string
  default     = "seir75.com"
}

variable "users" {
  description = <<-EOT
    Homework users, keyed by the UPN prefix (amosw -> amosw@seir75.com).
    Add an entry to onboard a user; remove it to offboard. Every user joins the group.
  EOT
  type = map(object({
    display_name = string
    given_name   = optional(string)
    surname      = optional(string)
    job_title    = optional(string, "SEIR multi-cloud homework user")
    # false = keep the user but remove them from the access group (revocation test).
    access = optional(bool, true)
  }))

  validation {
    condition     = !contains(keys(var.users), "chewbacca")
    error_message = "Chewbacca belongs to the lab; do not manage it here."
  }
}

variable "usage_location" {
  description = "Required for licence assignment."
  type        = string
  default     = "GB"
}

variable "group_name" {
  description = "Cloud-neutral access group (GCP now, AWS later)."
  type        = string
  default     = "SEIR_MultiCloud_Users"
}

variable "arc_machine_id" {
  description = "Resource ID of the Azure Arc machine (GCP VM seir-crosscloud-01)."
  type        = string
}

variable "assign_group_license" {
  description = "Assign the P2 licence to the group (group-based licensing)."
  type        = bool
  default     = true
}

variable "license_sku_id" {
  description = "skuId to assign to the group. Default = AAD_PREMIUM_P2."
  type        = string
  default     = "84a661c4-e949-4bd2-a560-ed7766fcaf2b"
}
