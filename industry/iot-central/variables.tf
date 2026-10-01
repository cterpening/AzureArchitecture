variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name."
  type        = string
  default     = "iotcentral"
}

variable "owner" {
  description = "Owner tag."
  type        = string
  default     = "iot-team"
}

variable "cost_center" {
  description = "Cost center tag."
  type        = string
  default     = "CC-000"
}

variable "data_classification" {
  description = "Data classification tag."
  type        = string
  default     = "Internal"
}

variable "display_name" {
  description = "IoT Central application display name."
  type        = string
  default     = "IoT Central Dev"
}

variable "subdomain" {
  description = "Globally unique subdomain for the IoT Central application."
  type        = string
  default     = "iotcentral-dev-sandbox"
}

variable "sku" {
  description = "IoT Central SKU (ST0, ST1, ST2)."
  type        = string
  default     = "ST1"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}
