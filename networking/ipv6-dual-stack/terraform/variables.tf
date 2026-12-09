variable "project_name" {
  type        = string
  default     = "dualstack"
  description = "Short lowercase workload name used in resource names."
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,15}$", var.project_name))
    error_message = "Use 2 to 16 lowercase letters or digits, starting with a letter."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "Choose dev, test or prod."
  }
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "ipv4_cidr" {
  type        = string
  default     = "10.42.0.0/16"
  description = "Dedicated, aligned IPv4 /16 aggregate from your address plan."
  validation {
    condition     = can(cidrnetmask(var.ipv4_cidr)) && try(cidrsubnet(var.ipv4_cidr, 0, 0) == var.ipv4_cidr && split("/", var.ipv4_cidr)[1] == "16", false)
    error_message = "Supply a network-aligned IPv4 /16, such as 10.42.0.0/16."
  }
}

variable "ipv6_cidr" {
  type        = string
  default     = "fd42:617a:7572::/48"
  description = "Dedicated IPv6 /48 aggregate. The example uses private unique local addresses."
  validation {
    condition     = can(cidrhost(var.ipv6_cidr, 0)) && can(regex("^[0-9a-fA-F:]+/48$", var.ipv6_cidr)) && try(cidrhost(var.ipv6_cidr, 0) == cidrhost("${split("/", var.ipv6_cidr)[0]}/128", 0), false)
    error_message = "Supply a network-aligned IPv6 /48."
  }
}

variable "enable_monitoring" {
  type    = bool
  default = true
}

variable "log_retention_days" {
  type    = number
  default = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730 && floor(var.log_retention_days) == var.log_retention_days
    error_message = "Use a whole number of days between 30 and 730."
  }
}

variable "probe_ssh_public_key" {
  type        = string
  default     = ""
  description = "Supplying your OpenSSH RSA public key provisions a private Debian probe VM on each side. Empty disables both."
  validation {
    condition     = trimspace(var.probe_ssh_public_key) == "" || can(regex("^ssh-rsa [A-Za-z0-9+/]+=*( [^\r\n]+)?$", trimspace(var.probe_ssh_public_key)))
    error_message = "Supply an OpenSSH RSA public key of at least 2048 bits or leave the input empty."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "probe_admin_username" {
  type        = string
  default     = "azureuser"
  description = "Local Linux account for the optional probe VMs."
}
