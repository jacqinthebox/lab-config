variable "context" {
  description = "Injected by Radius: resource, environment and runtime."
  type        = any
}

variable "ready_timeout" {
  description = "How long to wait for the Ready condition of the XR."
  type        = string
  default     = "15m"
}
