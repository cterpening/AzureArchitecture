# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "master" {
  name                                          = "snet-master"
  resource_group_name                           = azurerm_resource_group.main.name
  virtual_network_name                          = azurerm_virtual_network.main.name
  address_prefixes                              = ["10.0.0.0/23"]
  private_link_service_network_policies_enabled = false

  service_endpoints = ["Microsoft.ContainerRegistry"]
}

resource "azurerm_subnet" "worker" {
  name                 = "snet-worker"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/23"]

  service_endpoints = ["Microsoft.ContainerRegistry"]
}

module "openshift_main" {
  source  = "Azure/avm-res-redhatopenshift-openshiftcluster/azurerm"
  version = "0.0.4"

  name                = "aro-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
  cluster_profile = {
    domain       = "aro${var.environment}"
    version      = var.openshift_version
    fips_enabled = false
  }
  main_profile = {
    vm_size   = "Standard_D8s_v3"
    subnet_id = azurerm_subnet.master.id
  }
  api_server_profile = {
    visibility = "Public"
  }
  ingress_profile = {
    visibility = "Public"
  }
  service_principal = {
    client_id     = var.service_principal_client_id
    client_secret = var.service_principal_client_secret
  }
  worker_profile = {
    vm_size      = var.worker_vm_size
    disk_size_gb = 128
    node_count   = var.worker_count
    subnet_id    = azurerm_subnet.worker.id
  }
  network_profile = {
    pod_cidr     = "10.128.0.0/14"
    service_cidr = "172.30.0.0/16"
  }
  enable_telemetry = var.enable_avm_telemetry
}
