terraform {
  required_version = ">= 1.3.0"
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

resource "azurerm_resource_group" "this" {
  name     = "rg-hdinsight-${var.environment}"
  location = var.location
  tags     = local.tags
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "owner" {
  type    = string
  default = "data-team@example.com"
}
variable "cost_center" {
  type    = string
  default = "CC-DATA-001"
}

locals {
  storage_name = "sthdi${var.environment}${substr(md5(var.environment), 0, 6)}"
  tags = {
    Environment        = var.environment
    Workload           = "hdinsight"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}

resource "azurerm_storage_account" "this" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.this.name
  location                 = azurerm_resource_group.this.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_container" "this" {
  name                  = "hdinsight"
  storage_account_name  = azurerm_storage_account.this.name
  container_access_type = "private"
}

resource "azurerm_hdinsight_hadoop_cluster" "this" {
  name                = "hdi-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  cluster_version     = "4.0"
  tier                = "Standard"

  component_version {
    hadoop = "3.1"
  }

  gateway {
    password = "HdiGateway@123!"
    username = "hdiadmin"
  }

  storage_account {
    is_default           = true
    storage_account_key  = azurerm_storage_account.this.primary_access_key
    storage_container_id = azurerm_storage_container.this.id
  }

  roles {
    head_node {
      vm_size  = "Standard_D3_V2"
      username = "hdissh"
      password = "HdiSsh@123!"
    }
    worker_node {
      target_instance_count = 2
      vm_size               = "Standard_D3_V2"
      username              = "hdissh"
      password              = "HdiSsh@123!"
    }
    zookeeper_node {
      vm_size  = "Standard_A2_V2"
      username = "hdissh"
      password = "HdiSsh@123!"
    }
  }

  tags = local.tags
}

output "resource_group_name" {
  value = azurerm_resource_group.this.name
}
output "hdinsight_cluster_id" {
  value = azurerm_hdinsight_hadoop_cluster.this.id
}

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-azure-hdinsight"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-azure-hdinsight"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-azure-hdinsight"
  target_resource_id         = azurerm_hdinsight_hadoop_cluster.this.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

