terraform {
  required_version = ">= 1.13"
  required_providers {
    azurerm      = { source = "hashicorp/azurerm", version = "5.16.0" }
    mongodbatlas = { source = "mongodb/mongodbatlas", version = "2.23.0" }
  }
}

provider "azurerm" {
  features {}
}
provider "mongodbatlas" {}

variable "settings" {
  description = "Dedicated existing Atlas project, existing Azure client subnet and endpoint resource group."
  type = object({
    project_id     = string
    cluster_name   = string
    resource_group = string
    subnet_id      = string
    region         = string
    environment    = string
    owner          = string
    cost_center    = string
  })
  validation {
    condition = (
      can(regex("^[a-f0-9]{24}$", var.settings.project_id)) &&
      can(regex("^[a-z][a-z0-9-]{1,29}$", var.settings.cluster_name)) &&
      can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+/subnets/[^/]+$", var.settings.subnet_id)) &&
      contains(["eastus2", "westeurope"], var.settings.region)
    )
    error_message = "Supply the project ID, a valid cluster name and subnet ID and one of the supported regional mappings."
  }
}
locals {
  regions = { eastus2 = "US_EAST_2", westeurope = "EUROPE_WEST" }
  tags    = { Environment = var.settings.environment, Workload = var.settings.cluster_name, ManagedBy = "Terraform", Owner = var.settings.owner, CostCenter = var.settings.cost_center, DataClassification = "Confidential" }
}
data "mongodbatlas_project_ip_access_lists" "public" {
  project_id = var.settings.project_id
}

resource "mongodbatlas_advanced_cluster" "database" {
  project_id                     = var.settings.project_id
  name                           = var.settings.cluster_name
  cluster_type                   = "REPLICASET"
  backup_enabled                 = true
  pit_enabled                    = true
  termination_protection_enabled = true
  tags                           = local.tags
  replication_specs = [{
    region_configs = [{
      provider_name   = "AZURE"
      region_name     = local.regions[var.settings.region]
      priority        = 7
      electable_specs = { instance_size = "M10", node_count = 3 }
    }]
  }]
  lifecycle {
    precondition {
      condition     = length(data.mongodbatlas_project_ip_access_lists.public.results) == 0
      error_message = "Use a dedicated Atlas project with an empty database IP access list."
    }
  }
}

resource "mongodbatlas_privatelink_endpoint" "service" {
  project_id    = mongodbatlas_advanced_cluster.database.project_id
  provider_name = "AZURE"
  region        = var.settings.region
}
resource "azurerm_private_endpoint" "database" {
  name                = "pe-${var.settings.cluster_name}"
  location            = var.settings.region
  resource_group_name = var.settings.resource_group
  subnet_id           = var.settings.subnet_id
  tags                = local.tags
  private_service_connection {
    name                           = mongodbatlas_privatelink_endpoint.service.private_link_service_name
    private_connection_resource_id = mongodbatlas_privatelink_endpoint.service.private_link_service_resource_id
    is_manual_connection           = true
    request_message                = "Private database connectivity"
  }
}
resource "mongodbatlas_privatelink_endpoint_service" "binding" {
  project_id                  = mongodbatlas_advanced_cluster.database.project_id
  private_link_id             = mongodbatlas_privatelink_endpoint.service.private_link_id
  provider_name               = "AZURE"
  endpoint_service_id         = azurerm_private_endpoint.database.id
  private_endpoint_ip_address = azurerm_private_endpoint.database.private_service_connection[0].private_ip_address
}
output "private_link" {
  value = {
    projectId  = var.settings.project_id, cluster = var.settings.cluster_name,
    serviceId  = mongodbatlas_privatelink_endpoint.service.private_link_id,
    endpointId = azurerm_private_endpoint.database.id,
    endpointIp = mongodbatlas_privatelink_endpoint_service.binding.private_endpoint_ip_address
  }
}
