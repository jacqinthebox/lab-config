terraform {
  # Radius edge (commit f30f4c8c1) runs Terraform 1.17.3
  # (pkg/recipes/terraform/version.go).
  required_version = ">= 1.11, < 2.0"

  required_providers {
    # Exact pins. Radius builds its own root module, so a lock file in this
    # directory is not used at run time; these constraints are the real pin.
    azapi = {
      source  = "Azure/azapi"
      version = "2.14.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.81.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }
}
