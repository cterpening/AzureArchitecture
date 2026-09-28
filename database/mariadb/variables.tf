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
  default     = "mariadb"
}

variable "owner" {
  description = "Owner tag."
  type        = string
  default     = "db-team"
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

variable "admin_username" {
  description = "Admin login username."
  type        = string
  default     = "dbadmin"
}

variable "admin_password" {
  description = "Admin login password (sensitive)."
  type        = string
  default     = "P@ssw0rd123!"
  sensitive   = true
}

variable "sku_name" {
  description = "MariaDB SKU name."
  type        = string
  default     = "B_Gen5_1"
}

variable "storage_mb" {
  description = "Storage in MB."
  type        = number
  default     = 5120
}

variable "mariadb_version" {
  description = "MariaDB version (10.2 or 10.3)."
  type        = string
  default     = "10.3"
}
