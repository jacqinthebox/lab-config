terraform {
  # Radius edge (commit f30f4c8c1) runs Terraform 1.17.3
  # (pkg/recipes/terraform/version.go).
  required_version = ">= 1.11, < 2.0"

  required_providers {
    # Exact pin. Radius builds its own root module, so a lock file in this
    # directory is not used at run time; this constraint is the real pin.
    # Radius configures this provider itself (in-cluster credentials).
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.6.0"
    }
  }
}
