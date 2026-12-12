# Radius injects this; declaring it unlocks resource, environment and Azure
# scope metadata inside the recipe.
variable "context" {
  description = "Radius-provided information about the resource and its environment."
  type        = any
}

variable "location" {
  description = "Azure region for the server, for example westeurope."
  type        = string
  default     = "westeurope"
}

variable "database_name" {
  description = "Name of the database created on the server."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID."
  type        = string
}

variable "admin_group_object_id" {
  description = "Object ID of the Entra group that administers the server."
  type        = string
}

variable "admin_group_principal_name" {
  description = "Display name of that Entra group."
  type        = string
}

variable "size" {
  description = "Preset for compute and storage: small, medium or large."
  type        = string
  default     = "small"
  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "Size must be small, medium or large."
  }
}

variable "backup_retention_days" {
  description = "Backup retention in days."
  type        = number
  default     = 10
}

variable "zone" {
  description = "Availability zone for the primary."
  type        = string
  default     = "1"
}

variable "resource_group_name" {
  description = "Resource group for the server; default is the Azure scope of the Radius environment."
  type        = string
  default     = null
}

variable "vnet_id" {
  description = "Resource ID of the workload VNet, for the DNS zone link."
  type        = string
}

variable "vnet_name" {
  description = "Name of the workload VNet that hosts the server subnet."
  type        = string
}

variable "vnet_resource_group_name" {
  description = "Resource group of the workload VNet."
  type        = string
}

variable "subnet_cidr" {
  description = "Subnet inside the workload VNet, delegated to the database service."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace for diagnostics; null means none."
  type        = string
  default     = null
}
