terraform {
  required_version = ">= 1.6"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    msgraph = {
      source  = "microsoft/msgraph"
      version = "~> 0.2"
    }
  }

  # Local state on purpose: it is gitignored and holds the generated passwords.
  # 05-aws-extension reads outputs from this file via terraform_remote_state.
  backend "local" {
    path = "terraform.tfstate"
  }
}

# All providers authenticate with the signed-in Azure CLI account (the Owner).
provider "azuread" {
  tenant_id = var.tenant_id
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}

provider "msgraph" {
  tenant_id = var.tenant_id
}
