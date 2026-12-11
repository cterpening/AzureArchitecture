terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.58"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
  }
}

provider "azurerm" {
  features {}
  resource_provider_registrations = "none"
}

provider "azapi" {
  disable_default_output = true
}

variable "request" {
  description = "Normalized, platform-approved parameter file produced by request.py."
  type = object({
    requestId       = string
    mode            = string
    alias           = string
    displayName     = string
    managementGroup = string
    location        = string
    subscriptionId  = string
    billingScope    = string
    appGroupId      = string
    tags            = map(string)
    budgetAmount    = number
    budgetStart     = string
    budgetEmail     = string
  })
  validation {
    condition = (
      (var.request.mode == "create" && var.request.subscriptionId == "" && var.request.billingScope != "") ||
      (var.request.mode == "adopt" && var.request.subscriptionId != "" && var.request.billingScope == "")
    )
    error_message = "Create needs only a billing scope. Adoption needs only an existing subscription ID."
  }
}

resource "azurerm_subscription" "new" {
  count             = var.request.mode == "create" ? 1 : 0
  alias             = var.request.alias
  subscription_name = var.request.displayName
  billing_scope_id  = var.request.billingScope
  workload          = "Production"
  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}

locals {
  subscription_guid = var.request.mode == "create" ? azurerm_subscription.new[0].subscription_id : var.request.subscriptionId
  subscription_id   = "/subscriptions/${local.subscription_guid}"
}

resource "azurerm_management_group_subscription_association" "placement" {
  management_group_id = "/providers/Microsoft.Management/managementGroups/${var.request.managementGroup}"
  subscription_id     = local.subscription_id
}

resource "azapi_resource_action" "tags" {
  type        = "Microsoft.Resources/tags@2021-04-01"
  resource_id = "${local.subscription_id}/providers/Microsoft.Resources/tags/default"
  method      = "PATCH"
  body = {
    operation  = "Merge"
    properties = { tags = var.request.tags }
  }
  depends_on = [azurerm_management_group_subscription_association.placement]
}

resource "azurerm_consumption_budget_subscription" "baseline" {
  name            = "budget-${var.request.alias}"
  subscription_id = local.subscription_id
  amount          = var.request.budgetAmount
  time_grain      = "Monthly"

  time_period {
    start_date = var.request.budgetStart
  }

  notification {
    enabled        = true
    operator       = "GreaterThan"
    threshold      = 80
    threshold_type = "Actual"
    contact_emails = [var.request.budgetEmail]
  }

  depends_on = [azurerm_management_group_subscription_association.placement]
}

resource "azapi_resource" "application" {
  type      = "Microsoft.Resources/resourceGroups@2022-09-01"
  name      = "rg-${var.request.alias}-app"
  parent_id = local.subscription_id
  location  = var.request.location
  tags      = var.request.tags

  depends_on = [azurerm_management_group_subscription_association.placement]
}

resource "azurerm_role_assignment" "application" {
  scope                = azapi_resource.application.id
  role_definition_name = "Contributor"
  principal_type       = "Group"
  principal_id         = var.request.appGroupId
}

output "subscription_id" {
  value = local.subscription_guid
}

output "application_resource_group" {
  value = azapi_resource.application.id
}
