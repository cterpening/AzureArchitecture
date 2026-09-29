variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "workload" {
  description = "Workload name"
  type        = string
  default     = "labsvc"
}

variable "owner" {
  description = "Owner email / team"
  type        = string
  default     = "education-team@example.com"
}

variable "cost_center" {
  description = "Cost center code"
  type        = string
  default     = "CC-EDU-001"
}
