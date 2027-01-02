terraform {
  required_version = ">= 1.6"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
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

  # Own local state, gitignored: it holds the generated first password.
  backend "local" {
    path = "terraform.tfstate"
  }
}

# Signs in with the Azure CLI account.
provider "azuread" {
  tenant_id = var.tenant_id
}

# Signs in with Application Default Credentials. Workforce pools live at the
# organization, so API quota has to be charged to a project explicitly.
provider "google" {
  project               = var.project_id
  region                = var.region
  billing_project       = var.project_id
  user_project_override = true
}
