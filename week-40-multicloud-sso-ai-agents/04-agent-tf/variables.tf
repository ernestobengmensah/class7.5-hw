variable "tenant_id" {
  description = "Entra tenant ID."
  type        = string
}

variable "subscription_id" {
  description = "Azure subscription that holds the Arc resource group."
  type        = string
}

variable "arc_rg_name" {
  description = "Resource group the agent may read (data source only, never managed here)."
  type        = string
  default     = "SEIR-ARC-RG"
}

variable "gcp_project_id" {
  description = "GCP project for the agent service account and the workload identity pool."
  type        = string
}

variable "github_owner" {
  description = "GitHub account that owns the repo (name)."
  type        = string
}

variable "github_owner_id" {
  description = "Numeric GitHub owner ID (pinned: survives renames, can't be reused)."
  type        = string
  validation {
    condition     = can(regex("^[0-9]+$", var.github_owner_id))
    error_message = "github_owner_id must be the numeric owner ID."
  }
}

variable "github_repo" {
  description = "Repository name."
  type        = string
}

variable "github_repo_id" {
  description = "Numeric GitHub repository ID (pinned)."
  type        = string
  validation {
    condition     = can(regex("^[0-9]+$", var.github_repo_id))
    error_message = "github_repo_id must be the numeric repository ID."
  }
}

variable "github_environment" {
  description = "GitHub environment the -tf identities trust. Must NOT be the -cli environment."
  type        = string
  default     = "seir-ai-agent-tf"
  validation {
    condition     = var.github_environment != "seir-ai-agent"
    error_message = "seir-ai-agent belongs to the -cli identities; use a separate environment."
  }
}

variable "suffix" {
  description = "Name suffix for every object. Must NOT be cli."
  type        = string
  default     = "tf"
  validation {
    condition     = var.suffix != "cli" && can(regex("^[a-z0-9]+$", var.suffix))
    error_message = "suffix must be lowercase alphanumeric and not 'cli'."
  }
}
