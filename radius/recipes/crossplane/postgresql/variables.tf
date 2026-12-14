variable "context" {
  description = "Injected by Radius: resource, environment and runtime."
  type        = any
}

variable "ready_timeout" {
  description = "How long to wait for the Ready condition of the XR."
  type        = string
  default     = "30m"
}

variable "backup_retention_days" {
  description = "Platform input. Radius.Data/postgreSqlDatabases has no such property, so the developer cannot set it."
  type        = number
  default     = 10
}
