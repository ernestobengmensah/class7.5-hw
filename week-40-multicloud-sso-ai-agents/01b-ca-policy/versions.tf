terraform {
  required_version = ">= 1.6"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    msgraph = {
      source  = "microsoft/msgraph"
      version = "~> 0.2"
    }
  }

  backend "local" {
    path = "terraform.tfstate"
  }
}

# Signs in as the seir-terraform-ca app ONLY. The operator sets in the shell:
#   ARM_TENANT_ID, ARM_CLIENT_ID, ARM_CLIENT_SECRET   (secret lives only in env)
# use_cli = false so it never silently falls back to the Owner's CLI token.
provider "azuread" {
  tenant_id = var.tenant_id
  use_cli   = false
}

provider "msgraph" {
  tenant_id = var.tenant_id
  use_cli   = false
}
