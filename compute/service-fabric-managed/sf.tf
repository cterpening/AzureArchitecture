resource "azurerm_service_fabric_managed_cluster" "main" {
  name                = local.cluster_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  username            = var.admin_username
  password            = var.admin_password
  tags                = local.tags

  client_connection_port = 19000
  http_gateway_port      = 19080

  lb_rule {
    backend_port       = 443
    frontend_port      = 443
    probe_protocol     = "tcp"
    protocol           = "tcp"
    probe_request_path = "/"
  }

  node_type {
    name                   = "primary"
    primary                = true
    stateless              = false
    vm_size                = "Standard_D2s_v3"
    vm_image_publisher     = "MicrosoftWindowsServer"
    vm_image_offer         = "WindowsServer"
    vm_image_sku           = "2022-Datacenter"
    vm_image_version       = "latest"
    application_port_range = "20000-30000"
    ephemeral_port_range   = "49152-65534"
    vm_instance_count      = 3
    data_disk_size_gb      = 128
  }
}
