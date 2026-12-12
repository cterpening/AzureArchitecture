terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
  }
}
provider "azapi" {}
variable "resource_group_id" {
  type = string
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+$", var.resource_group_id))
    error_message = "Supply one workload resource group ID."
  }
}

variable "enforce_storage" {
  type        = bool
  default     = false
  description = "Deny public storage networking and shared-key access in the pilot group."
}
locals {
  enforced = var.enforce_storage ? toset(["network", "identity"]) : toset([])
  controls = { for c in jsondecode(file("${path.module}/../controls.json")) : c.key => c }
}
resource "azapi_resource" "benchmark" {
  for_each  = local.controls
  type      = "Microsoft.Authorization/policyAssignments@2024-05-01"
  name      = "baseline-${each.key}"
  parent_id = var.resource_group_id
  body = {
    properties = {
      displayName        = "${each.value.benchmark} - ${each.key}"
      policyDefinitionId = "/providers/Microsoft.Authorization/policyDefinitions/${each.value.definitionId}"
      definitionVersion  = each.value.version
      enforcementMode    = contains(local.enforced, each.key) ? "Default" : "DoNotEnforce"
      parameters         = merge(each.value.parameters, contains(local.enforced, each.key) ? { effect = { value = "Deny" } } : {})
    }
  }
}
output "assignments" { value = { for key, assignment in azapi_resource.benchmark : key => assignment.id } }
