variable "project_name" {
  description = "Project name (lowercase alphanumeric, max 12 chars)"
  type        = string
  validation {
    condition     = length(var.project_name) <= 12 && can(regex("^[a-z0-9]+$", var.project_name))
    error_message = "Lowercase alphanumeric, max 12 chars."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region (must support OpenAI + AI Search)"
  type        = string
  default     = "eastus"
}

variable "resource_suffix" {
  description = "Optional resource name suffix"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Extra tags"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner tag"
  type        = string
  default     = "AI-Team"
}

variable "cost_center" {
  description = "Cost center tag"
  type        = string
  default     = "AI-ML"
}

variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Must be 30-730."
  }
}

variable "openai_sku" {
  description = "Azure OpenAI SKU"
  type        = string
  default     = "S0"
}

variable "ai_search_sku" {
  description = "Azure AI Search tier"
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["free", "basic", "standard", "standard2", "standard3"], var.ai_search_sku)
    error_message = "Must be free, basic, standard, standard2, or standard3."
  }
}

variable "ai_search_replica_count" {
  description = "Number of AI Search replicas (min 2 for SLA)"
  type        = number
  default     = 1
}

variable "ai_search_partition_count" {
  description = "Number of AI Search partitions"
  type        = number
  default     = 1
}

variable "semantic_search_sku" {
  description = "AI Search semantic search tier (free|standard)"
  type        = string
  default     = "free"
  validation {
    condition     = contains(["free", "standard"], var.semantic_search_sku)
    error_message = "Must be free or standard."
  }
}

variable "openai_deployments" {
  description = "OpenAI model deployments"
  type = list(object({
    name     = string
    model    = string
    version  = string
    capacity = number
  }))
  # rev B: gpt-4o 2024-05-13 → 2024-11-20; text-embedding-ada-002 → text-embedding-3-large
  default = [
    { name = "gpt-4o", model = "gpt-4o", version = "2024-11-20", capacity = 10 },
    { name = "text-embedding-3-large", model = "text-embedding-3-large", version = "1", capacity = 30 }
  ]
}

variable "deploy_function_app" {
  description = "Deploy Azure Functions RAG orchestrator"
  type        = bool
  default     = true
}

variable "function_app_sku" {
  description = "App Service Plan SKU for Functions"
  type        = string
  default     = "Y1"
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
