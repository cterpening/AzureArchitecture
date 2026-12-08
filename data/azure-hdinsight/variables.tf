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

variable "gateway_password" {
  description = "Password for the HDInsight HTTPS gateway administrator."
  type        = string
  nullable    = false
  sensitive   = true
}

variable "node_password" {
  description = "SSH password for the HDInsight cluster nodes."
  type        = string
  nullable    = false
  sensitive   = true
}

variable "head_node_vm_size" {
  description = "HDInsight head node size available in the target region."
  type        = string
  default     = "Standard_E4a_V4"
}

variable "worker_node_vm_size" {
  description = "HDInsight worker node size available in the target region."
  type        = string
  default     = "Standard_E4a_V4"
}
