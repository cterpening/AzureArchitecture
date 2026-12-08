variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)."
  type        = string
  default     = "CC-000"
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostics, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

variable "vnet_address_space" {
  description = "Address space for the hub VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for GatewaySubnet (must be /27 or larger)"
  type        = string
  default     = "10.0.255.224/27"
}

variable "onprem_address_space" {
  description = "On-premises network address space"
  type        = string
  default     = "192.168.0.0/16"
}

variable "onprem_gateway_ip" {
  description = "Public IP address of the on-premises VPN device"
  type        = string
  default     = "203.0.113.1"
}

variable "shared_key" {
  description = "Pre-shared key for the VPN connection"
  type        = string
  sensitive   = true
  default     = "changeme-use-keyvault"
}

variable "enable_expressroute" {
  description = "Deploy an ExpressRoute Gateway alongside the VPN Gateway"
  type        = bool
  default     = false
}
variable "data_classification" {
  type    = string
  default = "Internal"
}

variable "tags" {
  description = "Additional tags merged onto all resources"
  type        = map(string)
  default     = {}
}

variable "workload" {
  description = "Workload name used in resource naming and CAF tags"
  type        = string
  default     = "er-vpn-coexist"
}
