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
  description = "Entra group that gets cluster admin through Azure RBAC."
  type        = string
}

variable "node_subnet_id" {
  type = string
}
