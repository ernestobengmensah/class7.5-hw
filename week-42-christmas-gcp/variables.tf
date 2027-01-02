variable "tenant_id" {
  description = "Entra tenant ID."
  type        = string
}

variable "organization_id" {
  description = "Numeric GCP organization ID that owns the workforce pool."
  type        = string
}

variable "project_id" {
  description = "GCP project that holds the bucket."
  type        = string
}

variable "region" {
  description = "Bucket location."
  type        = string
  default     = "us-central1"
}

variable "upn_domain" {
  description = "Verified Entra domain for the user."
  type        = string
  default     = "seir75.com"
}

variable "mfa_group_name" {
  description = "Existing group (week 40) that the MFA Conditional Access policy and the P2 licence are attached to."
  type        = string
  default     = "SEIR_MultiCloud_Users"
}

variable "pool_id" {
  description = "Workforce pool ID. Globally unique, and reserved for about 30 days after a destroy."
  type        = string
  default     = "north-pole-workforce"
}

variable "provider_id" {
  description = "OIDC provider ID inside the pool."
  type        = string
  default     = "entra-sleigh"
}
