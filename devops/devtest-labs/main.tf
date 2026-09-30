terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "workload" {
  type    = string
  default = "devtest-labs"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

variable "cost_center" {
  type    = string
  default = "CC-001"
}

variable "data_classification" {
  type    = string
  default = "Internal"
}

locals {
  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${var.workload}-${var.environment}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_dev_test_lab" "this" {
  name                = "dtl-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_dev_test_policy" "vm_count" {
  name                = "UserOwnedLabVmCount"
  lab_name            = azurerm_dev_test_lab.this.name
  resource_group_name = azurerm_resource_group.this.name
  policy_set_name     = "default"
  threshold           = "5"
  evaluator_type      = "MaxValuePolicy"
  fact_data           = "UserOwnedLabVmCount"
}

resource "azurerm_dev_test_policy" "vm_size" {
  name                = "LabVmSize"
  lab_name            = azurerm_dev_test_lab.this.name
  resource_group_name = azurerm_resource_group.this.name
  policy_set_name     = "default"
  threshold           = jsonencode(["Standard_B2s", "Standard_B4ms", "Standard_D2s_v3"])
  evaluator_type      = "AllowedValuesPolicy"
  fact_data           = "LabVmSize"
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-devtest-labs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-devtest-labs"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-devtest-labs"
  target_resource_id         = azurerm_dev_test_lab.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

