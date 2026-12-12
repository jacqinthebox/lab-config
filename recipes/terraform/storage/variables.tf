# Radius injects this; declaring it unlocks resource, environment and Azure
# scope metadata inside the recipe.
variable "context" {
  description = "Radius-provided information about the resource and its environment."
  type        = any
}

variable "location" {
  description = "Azure region for the account, for example westeurope."
  type        = string
  default     = "westeurope"
}

variable "size" {
  description = "Preset for performance: small (Standard LRS) or large (Premium ZRS)."
  type        = string
  default     = "small"
  validation {
    condition     = contains(["small", "large"], var.size)
    error_message = "Size must be small or large."
  }
}

variable "resource_group_name" {
  description = "Resource group for the account; default is the Azure scope of the Radius environment."
  type        = string
  default     = null
}
