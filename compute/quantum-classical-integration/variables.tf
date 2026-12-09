variable "project_name" {
  type        = string
  description = "Lowercase workload name used in resource names."
  default     = "quantumapp"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,14}$", var.project_name))
    error_message = "Use 2 to 15 lowercase letters and digits, starting with a letter."
  }
}
variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "Use dev, test or prod."
  }
}
variable "location" {
  type    = string
  default = "eastus"
}
variable "storage_account_name" {
  type        = string
  description = "Globally unique name for a new account dedicated to Quantum job data."
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "Use 3 to 24 lowercase letters or digits."
  }
}
variable "provider_sku" {
  type        = string
  description = "Approved IonQ offering in the selected region, as returned by az quantum offerings list."
  validation {
    condition     = trimspace(var.provider_sku) != ""
    error_message = "Choose an IonQ SKU available to this subscription."
  }
}
variable "submitter_group_id" {
  type        = string
  default     = ""
  description = "Optional Entra group object ID for job submitters."
  validation {
    condition     = var.submitter_group_id == "" || can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.submitter_group_id))
    error_message = "Use an Entra group object ID or an empty string."
  }
}
variable "enable_monitoring" {
  type    = bool
  default = true
}
variable "owner" {
  type    = string
  default = "platform-team"
}
variable "cost_center" {
  type    = string
  default = "engineering"
}
