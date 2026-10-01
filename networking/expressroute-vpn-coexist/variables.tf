variable "location" {
  description = "Azure region for all gateway and network resources"
  type        = string
  default     = "eastus"
}

variable "vnet_address_space" {
  description = "Address space for the virtual network containing the gateway subnet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for GatewaySubnet (must be named GatewaySubnet)"
  type        = string
  default     = "10.0.255.0/27"
}

variable "onprem_address_space" {
  description = "On-premises network address space advertised via local network gateway"
  type        = string
  default     = "192.168.0.0/16"
}

variable "onprem_gateway_ip" {
  description = "Public IP address of the on-premises VPN device"
  type        = string
  default     = "1.2.3.4"
}

variable "shared_key" {
  description = "Pre-shared key for the IPsec VPN tunnel"
  type        = string
  sensitive   = true
  default     = "change-me-before-deploy"
}

variable "enable_expressroute" {
  description = "Deploy an ExpressRoute Gateway alongside the VPN Gateway for coexistence"
  type        = bool
  default     = false
}

variable "environment" {
  description = "Deployment environment name (e.g. prod, dev, staging)"
  type        = string
  default     = "prod"
}

variable "workload" {
  description = "Workload name used in resource naming and CAF tags"
  type        = string
  default     = "er-vpn-coexist"
}

variable "owner" {
  description = "Owner or team responsible for this workload (CAF tag)"
  type        = string
  default     = "network-team@example.com"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (CAF tag)"
  type        = string
  default     = "CC-NET-001"
}

variable "enable_monitoring" {
  description = "Enable monitoring resources (Log Analytics, UAMI, diagnostic settings)"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30
}
