data "azapi_resource" "ascs_frontend" {
  count                  = var.enable_ha ? 1 : 0
  type                   = "Microsoft.Network/loadBalancers@2025-01-01"
  resource_id            = module.lb_ascs[0].resource_id
  response_export_values = ["properties.frontendIPConfigurations"]
}

data "azapi_resource" "hana_frontend" {
  count                  = var.enable_ha ? 1 : 0
  type                   = "Microsoft.Network/loadBalancers@2025-01-01"
  resource_id            = module.lb_hana[0].resource_id
  response_export_values = ["properties.frontendIPConfigurations"]
}
