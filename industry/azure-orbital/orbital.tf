resource "azurerm_log_analytics_workspace" "main" {
  name                = local.workspace_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_orbital_spacecraft" "main" {
  name                = local.spacecraft_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  norad_id            = tostring(var.norad_id)
  title_line          = "ISS (ZARYA)"
  tags                = local.tags

  two_line_elements = [
    "1 25544U 98067A   21156.30527927  .00003432  00000-0  70541-4 0  9993",
    "2 25544  51.6445 213.7621 0003475  90.8339 270.1338 15.48930856285869"
  ]

  links {
    name                 = "Downlink-S-Band"
    direction            = "Downlink"
    polarization         = "RHCP"
    bandwidth_mhz        = 1
    center_frequency_mhz = 2250
  }
}
