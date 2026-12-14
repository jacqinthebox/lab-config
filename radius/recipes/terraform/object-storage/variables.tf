variable "context" {
  description = "Injected by Radius: resource, environment and Azure scope."
  type        = any
}

# Platform inputs. They come from the Radius environment (recipeParameters),
# never from the developer. No defaults: a missing input must fail the plan.
variable "location" {
  type = string
}

variable "tags" {
  description = "Platform tags. The recipe adds building-block and instance."
  type        = map(string)
}

variable "log_analytics_workspace_id" {
  type = string
}

variable "private_endpoint_subnet_id" {
  type = string
}

variable "blob_private_dns_zone_id" {
  type = string
}
