terraform {
  required_version = ">= 1.6"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0" # same major as 01-user-mfa
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Own local state (gitignored). Never reads or imports 01, 01b or the -cli objects.
  backend "local" {
    path = "terraform.tfstate"
  }
}

# Azure: the signed-in Azure CLI account (Owner + Global Administrator). No service principal secrets.
provider "azuread" {
  tenant_id = var.tenant_id
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}

# Google: Application Default Credentials (gcloud auth application-default login), not gcloud's own login.
provider "google" {
  project = var.gcp_project_id
}
