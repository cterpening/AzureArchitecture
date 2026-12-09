variable "project_name" {
  description = "Project identifier for resource naming (lowercase alphanumeric, max 12 chars)"
  type        = string

  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric/hyphens and at most 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Additional tags merged onto every resource"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------
# SAP System
# ---------------------------------------------------------------------------

variable "sap_sid" {
  description = "SAP System ID (3 uppercase alphanumeric characters, e.g. HN1)"
  type        = string

  validation {
    condition     = can(regex("^[A-Z0-9]{3}$", var.sap_sid))
    error_message = "sap_sid must be exactly 3 uppercase alphanumeric characters."
  }
}

variable "sap_ascs_instance_num" {
  description = "SAP ASCS instance number (00-97, two digits)"
  type        = number
  default     = 0

  validation {
    condition     = var.sap_ascs_instance_num >= 0 && var.sap_ascs_instance_num <= 97
    error_message = "sap_ascs_instance_num must be between 0 and 97."
  }
}

variable "admin_username" {
  description = "Admin username for all SAP VMs"
  type        = string
  default     = "sapadmin"
}

variable "admin_ssh_public_key" {
  description = "SSH public key for VM admin authentication"
  type        = string
  sensitive   = true
}

# ---------------------------------------------------------------------------
# High Availability
# ---------------------------------------------------------------------------

variable "enable_ha" {
  description = "Deploy ASCS/ERS pair and HANA pair with internal load balancers for HA"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# ASCS / Central Services
# ---------------------------------------------------------------------------

variable "ascs_vm_size" {
  description = "VM size for SAP ASCS/ERS nodes"
  type        = string
  default     = "Standard_D4s_v5"
}

variable "ascs_os_disk_size_gb" {
  description = "ASCS OS disk size in GB"
  type        = number
  default     = 128
}

# ---------------------------------------------------------------------------
# Application Servers
# ---------------------------------------------------------------------------

variable "app_server_count" {
  description = "Number of SAP application server VMs"
  type        = number
  default     = 2

  validation {
    condition     = var.app_server_count >= 1 && var.app_server_count <= 20
    error_message = "app_server_count must be between 1 and 20."
  }
}

variable "app_vm_size" {
  description = "VM size for SAP application servers"
  type        = string
  default     = "Standard_D8s_v5"
}

variable "app_os_disk_size_gb" {
  description = "Application server OS disk size in GB"
  type        = number
  default     = 128
}

# ---------------------------------------------------------------------------
# HANA Database
# ---------------------------------------------------------------------------

variable "hana_vm_size" {
  description = "VM size for SAP HANA DB nodes (M-series required for production; E-series for dev/test)"
  type        = string
  default     = "Standard_E16s_v5"
}

variable "hana_os_disk_size_gb" {
  description = "HANA OS disk size in GB"
  type        = number
  default     = 256
}

variable "hana_data_disk_size_gb" {
  description = "HANA /hana/data disk size in GB"
  type        = number
  default     = 512
}

variable "hana_log_disk_size_gb" {
  description = "HANA /hana/log disk size in GB"
  type        = number
  default     = 256
}

variable "hana_shared_disk_size_gb" {
  description = "HANA /hana/shared disk size in GB"
  type        = number
  default     = 256
}

variable "hana_backup_disk_size_gb" {
  description = "HANA /hana/backup disk size in GB"
  type        = number
  default     = 1024
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------

variable "vnet_address_space" {
  description = "CIDR block for the virtual network"
  type        = string
  default     = "10.1.0.0/16"
}

variable "subnet_app_prefix" {
  description = "CIDR for the SAP application tier subnet"
  type        = string
  default     = "10.1.0.0/24"
}

variable "subnet_db_prefix" {
  description = "CIDR for the SAP database tier subnet"
  type        = string
  default     = "10.1.1.0/24"
}

variable "subnet_mgmt_prefix" {
  description = "CIDR for the management/jump subnet"
  type        = string
  default     = "10.1.2.0/24"
}

variable "subnet_anf_prefix" {
  description = "CIDR for Azure NetApp Files delegated subnet"
  type        = string
  default     = "10.1.3.0/24"
}

variable "subnet_bastion_prefix" {
  description = "CIDR for AzureBastionSubnet (must be /27 or larger)"
  type        = string
  default     = "10.1.4.0/27"
}

variable "enable_bastion" {
  description = "Deploy Azure Bastion for secure VM management"
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Azure NetApp Files
# ---------------------------------------------------------------------------

variable "enable_anf" {
  description = "Deploy Azure NetApp Files for shared SAP volumes (SAPMNT, HANA)"
  type        = bool
  default     = false
}

variable "anf_service_level" {
  description = "Azure NetApp Files service level"
  type        = string
  default     = "Premium"

  validation {
    condition     = contains(["Standard", "Premium", "Ultra"], var.anf_service_level)
    error_message = "anf_service_level must be Standard, Premium, or Ultra."
  }
}

variable "anf_pool_size_tib" {
  description = "Azure NetApp Files capacity pool size in TiB (minimum 4)"
  type        = number
  default     = 4

  validation {
    condition     = var.anf_pool_size_tib >= 4 && var.anf_pool_size_tib <= 500
    error_message = "anf_pool_size_tib must be between 4 and 500."
  }
}

# ---------------------------------------------------------------------------
# Monitoring
# ---------------------------------------------------------------------------

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
