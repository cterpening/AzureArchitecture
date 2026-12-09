variable "project_name" {
  description = "Project name used in resource naming (lowercase alphanumeric and hyphens, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric with hyphens, max 12 characters."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Primary Azure region"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Additional tags to merge onto all resources"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Team or individual responsible for this deployment (used in tags)"
  type        = string
  default     = "game-team"
}

variable "cost_center" {
  description = "Cost center code for billing attribution (used in tags)"
  type        = string
  default     = "gaming-001"
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------

variable "vnet_address_space" {
  description = "Address space for the virtual network"
  type        = string
  default     = "10.10.0.0/16"
}

variable "subnet_aks_prefix" {
  description = "CIDR prefix for the AKS node pool subnet"
  type        = string
  default     = "10.10.1.0/24"
}

variable "subnet_data_prefix" {
  description = "CIDR prefix for the data tier subnet (Redis, Cosmos private endpoints)"
  type        = string
  default     = "10.10.2.0/24"
}

variable "subnet_apim_prefix" {
  description = "CIDR prefix for the API Management subnet"
  type        = string
  default     = "10.10.3.0/24"
}

# ---------------------------------------------------------------------------
# AKS game servers
# ---------------------------------------------------------------------------

variable "aks_kubernetes_version" {
  description = "Kubernetes version for the AKS cluster"
  type        = string
  default     = null
}

variable "aks_system_vm_size" {
  description = "VM size for the AKS system node pool"
  type        = string
  default     = "Standard_D2ds_v5"
}

variable "aks_game_vm_size" {
  description = "VM size for the AKS game server node pool"
  type        = string
  default     = "Standard_F8s_v2"
}

variable "aks_game_node_count" {
  description = "Initial game server node count"
  type        = number
  default     = 3
}

variable "aks_game_min_count" {
  description = "Minimum game server node count (autoscaler)"
  type        = number
  default     = 2
}

variable "aks_game_max_count" {
  description = "Maximum game server node count (autoscaler)"
  type        = number
  default     = 20
}

# ---------------------------------------------------------------------------
# Cosmos DB
# ---------------------------------------------------------------------------

variable "cosmos_consistency_level" {
  description = "Cosmos DB account consistency level"
  type        = string
  default     = "Session"
  validation {
    condition     = contains(["Eventual", "ConsistentPrefix", "Session", "BoundedStaleness", "Strong"], var.cosmos_consistency_level)
    error_message = "cosmos_consistency_level must be a valid Cosmos DB consistency level."
  }
}

variable "cosmos_additional_regions" {
  description = "Additional geo-replication regions for Cosmos DB"
  type        = list(string)
  default     = []
}

# ---------------------------------------------------------------------------
# Redis Cache
# ---------------------------------------------------------------------------

variable "redis_sku_name" {
  description = "Redis Cache SKU"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.redis_sku_name)
    error_message = "redis_sku_name must be Basic, Standard, or Premium."
  }
}

variable "redis_family" {
  description = "Redis Cache family (C for Basic/Standard, P for Premium)"
  type        = string
  default     = "C"
}

variable "redis_capacity" {
  description = "Redis Cache capacity (size within the family)"
  type        = number
  default     = 1
}

# ---------------------------------------------------------------------------
# Event Hubs
# ---------------------------------------------------------------------------

variable "eventhub_sku" {
  description = "Event Hubs namespace SKU"
  type        = string
  default     = "Standard"
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.eventhub_sku)
    error_message = "eventhub_sku must be Basic, Standard, or Premium."
  }
}

variable "eventhub_capacity" {
  description = "Event Hubs throughput units (Standard) or processing units (Premium)"
  type        = number
  default     = 2
}

variable "eventhub_partition_count" {
  description = "Number of partitions for the telemetry event hub"
  type        = number
  default     = 8
}

variable "eventhub_message_retention" {
  description = "Message retention in days for the telemetry event hub"
  type        = number
  default     = 3
  validation {
    condition     = var.eventhub_message_retention >= 1 && var.eventhub_message_retention <= 7
    error_message = "eventhub_message_retention must be between 1 and 7."
  }
}

# ---------------------------------------------------------------------------
# Real-time communication
# ---------------------------------------------------------------------------

variable "enable_web_pubsub" {
  description = "Deploy Azure Web PubSub for real-time game events"
  type        = bool
  default     = true
}

variable "web_pubsub_sku" {
  description = "Azure Web PubSub SKU"
  type        = string
  default     = "Standard_S1"
}

variable "web_pubsub_capacity" {
  description = "Azure Web PubSub unit capacity"
  type        = number
  default     = 1
}

# ---------------------------------------------------------------------------
# API Management
# ---------------------------------------------------------------------------

variable "enable_api_management" {
  description = "Deploy Azure API Management for the game backend API gateway"
  type        = bool
  default     = true
}

variable "apim_sku_name" {
  description = "API Management SKU (Developer has no SLA; use Standard or Premium for prod)"
  type        = string
  default     = "Developer_1"
}

variable "apim_publisher_email" {
  description = "Publisher email address for API Management notifications"
  type        = string
  default     = "ops@example.com"
}

variable "apim_publisher_name" {
  description = "Publisher display name for the API Management portal"
  type        = string
  default     = "Game Platform Team"
}

# ---------------------------------------------------------------------------
# Azure Front Door
# ---------------------------------------------------------------------------

variable "enable_front_door" {
  description = "Deploy Azure Front Door for global load balancing and CDN"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# Storage
# ---------------------------------------------------------------------------

variable "storage_replication_type" {
  description = "Storage account replication type for game assets"
  type        = string
  default     = "LRS"
  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "storage_replication_type must be a valid Azure Storage replication type."
  }
}

# ---------------------------------------------------------------------------
# Monitoring
# ---------------------------------------------------------------------------

variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days"
  type        = number
  default     = 90
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "key_vault_sku" {
  description = "Key Vault SKU tier"
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "key_vault_sku must be 'standard' or 'premium'."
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
