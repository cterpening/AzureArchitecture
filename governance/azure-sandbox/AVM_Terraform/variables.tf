variable "prefix" {
  type        = string
  default     = "sanddev"
  description = "Short lowercase name for dedicated sandbox resources."
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,11}$", var.prefix))
    error_message = "Use 3–12 lowercase letters or digits, beginning with a letter."
  }
}
variable "location" {
  type    = string
  default = "eastus2"
}
variable "network_slot" {
  type        = number
  default     = 0
  description = "Select one of 64 disjoint /14 blocks inside 10.0.0.0/8. The first and second nonzero /16 blocks become shared and app."
  validation {
    condition     = var.network_slot == floor(var.network_slot) && var.network_slot >= 0 && var.network_slot <= 63
    error_message = "Choose an integer network slot from 0 through 63."
  }
}
variable "modules" {
  type = object({
    application_network = optional(bool, false)
    bastion             = optional(bool, false)
    linux_jumpbox       = optional(bool, false)
    linux_workload      = optional(bool, false)
    ssh_public_key      = optional(string, "")
    operator_group_id   = optional(string, "")
  })
  default = {}
  validation {
    condition     = !var.modules.linux_workload || var.modules.linux_jumpbox
    error_message = "Enable the Linux VM before adding workload egress and its data disk."
  }
  validation {
    condition     = (!var.modules.bastion || var.modules.application_network) && (!var.modules.linux_jumpbox || var.modules.bastion)
    error_message = "Enable the application network before Bastion and Bastion before the Linux jump box."
  }
  validation {
    condition     = var.modules.linux_jumpbox ? can(regex("^ssh-rsa [A-Za-z0-9+/]{300,}={0,2}( [^\r\n]+)?$", trimspace(var.modules.ssh_public_key))) : var.modules.ssh_public_key == ""
    error_message = "Supply an OpenSSH RSA public key only for the Linux jump box."
  }
  validation {
    condition     = var.modules.operator_group_id == "" || (var.modules.linux_jumpbox && can(regex("(?i)^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$", var.modules.operator_group_id)))
    error_message = "Supply an Entra group object ID only when enabling the Linux jump box."
  }
}
variable "enable_monitoring" {
  type        = bool
  default     = true
  description = "Collect shared VNet resource logs and optional Bastion audit logs."
}
variable "tags" {
  type    = map(string)
  default = {}
}

variable "linux_admin_username" {
  type        = string
  default     = "sandboxops"
  description = "Local account for the supplied SSH public key. Use a Linux account name permitted by Azure."
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
