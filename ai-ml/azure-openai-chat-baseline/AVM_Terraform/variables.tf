# Basic Configuration
variable "project_name" {
  description = "Name of the project, used as a prefix for resource names"
  type        = string

  validation {
    condition     = length(var.project_name) <= 10 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must be 10 characters or less and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus"
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "cost_center" {
  description = "Cost center for resource tagging and billing"
  type        = string
  default     = "AI-ML"
}

# Azure OpenAI Configuration
variable "openai_sku_name" {
  description = "SKU for Azure OpenAI Service"
  type        = string
  default     = "S0"

  validation {
    condition     = contains(["S0"], var.openai_sku_name)
    error_message = "OpenAI SKU must be S0."
  }
}

variable "gpt_model_name" {
  description = "GPT model name (select a model supported in your region and deployment SKU)"
  type        = string
  default     = "gpt-4o"
}

variable "gpt_model_version" {
  description = "GPT model version (use '2024-11-20' for gpt-4o)"
  type        = string
  default     = "2024-11-20"
}

variable "gpt_deployment_capacity" {
  description = "GPT deployment capacity (TPM in thousands)"
  type        = number
  default     = 10
}

variable "embedding_model_name" {
  description = "Embedding model name (rev B: default updated from text-embedding-ada-002 to text-embedding-3-large)"
  type        = string
  default     = "text-embedding-3-large"
}

variable "embedding_model_version" {
  description = "Embedding model version"
  type        = string
  default     = "1"
}

variable "embedding_deployment_capacity" {
  description = "Embedding deployment capacity"
  type        = number
  default     = 10
}

# Cognitive Search Configuration
variable "search_sku" {
  description = "SKU for Azure Cognitive Search"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["basic", "standard", "standard2", "standard3", "storage_optimized_l1", "storage_optimized_l2"], var.search_sku)
    error_message = "Search SKU must be a valid Cognitive Search SKU."
  }
}

variable "search_replica_count" {
  description = "Number of replicas for Cognitive Search"
  type        = number
  default     = 1

  validation {
    condition     = var.search_replica_count >= 1 && var.search_replica_count <= 12
    error_message = "Replica count must be between 1 and 12."
  }
}

variable "search_partition_count" {
  description = "Number of partitions for Cognitive Search"
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 2, 3, 4, 6, 12], var.search_partition_count)
    error_message = "Partition count must be 1, 2, 3, 4, 6, or 12."
  }
}

variable "enable_semantic_search" {
  description = "Enable semantic search for Cognitive Search"
  type        = bool
  default     = true
}

# Cosmos DB Configuration
variable "cosmos_consistency_level" {
  description = "Cosmos DB consistency level"
  type        = string
  default     = "Session"

  validation {
    condition     = contains(["Eventual", "ConsistentPrefix", "Session", "BoundedStaleness", "Strong"], var.cosmos_consistency_level)
    error_message = "Consistency level must be a valid Cosmos DB consistency level."
  }
}

# Storage Configuration
variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "Storage replication type must be valid."
  }
}

# App Service Configuration
variable "app_service_sku" {
  description = "SKU for the App Service Plan"
  type        = string
  default     = "P1v3"
}

# Networking Configuration
variable "enable_private_endpoints" {
  description = "Enable private endpoints for services (requires VNet)"
  type        = bool
  default     = false
}

variable "vnet_address_space" {
  description = "Address space for the Virtual Network"
  type        = string
  default     = "10.0.0.0/16"
}

variable "allowed_ip_addresses" {
  description = "List of IP addresses allowed to access services"
  type        = list(string)
  default     = []
}

variable "allowed_origins" {
  description = "Allowed origins for CORS"
  type        = list(string)
  default     = ["*"]
}

# Security Configuration
variable "enable_content_safety" {
  description = "Enable Azure Content Safety for content moderation"
  type        = bool
  default     = false
}

# Monitoring Configuration
variable "log_retention_days" {
  description = "Number of days to retain logs in Log Analytics"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}
variable "enable_monitoring" {
  description = "Enable Log Analytics workspace, diagnostic settings, and monitoring resources (CAF optional)."
  type        = bool
  default     = true
}

variable "document_export_audience" {
  description = "Optional client ID of a single-tenant Entra API with the Documents.Generate app role. Empty disables Word export."
  type        = string
  default     = ""
  validation {
    condition     = var.document_export_audience == "" || can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.document_export_audience))
    error_message = "Supply a client ID (GUID), or leave the audience empty to disable export."
  }
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
