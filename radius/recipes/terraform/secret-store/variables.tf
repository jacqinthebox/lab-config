variable "context" {
  description = "Injected by Radius: resource, environment and Azure scope."
  type        = any
}

# Platform inputs. They come from the Radius environment (recipeParameters),
# never from the developer. No defaults: a missing input must fail the plan.
variable "location" {
  type = string
}

variable "tenant_id" {
  type = string
}

variable "tags" {
  description = "Platform tags. The recipe adds building-block and instance."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  type = string
}

variable "admin_group_object_id" {
  description = "Entra group that gets Key Vault Administrator on the vault."
  type        = string
}

variable "private_endpoint_subnet_id" {
  type = string
}

variable "vault_private_dns_zone_id" {
  type = string
}

variable "is_purge_protection_enabled" {
  description = "Turn off only in a lab: a purge-protected vault keeps its name reserved after delete, so a redeploy of the same resource fails."
  type        = bool
  default     = true
}
