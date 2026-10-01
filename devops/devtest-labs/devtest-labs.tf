# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_dev_test_lab" "main" {
  name                = "dtl-${var.workload}-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

resource "azurerm_dev_test_policy" "vm_count" {
  name                = "UserOwnedLabVmCount"
  lab_name            = azurerm_dev_test_lab.main.name
  resource_group_name = azurerm_resource_group.main.name
  policy_set_name     = "default"
  threshold           = "5"
  evaluator_type      = "MaxValuePolicy"
  fact_data           = "UserOwnedLabVmCount"
}

resource "azurerm_dev_test_policy" "vm_size" {
  name                = "LabVmSize"
  lab_name            = azurerm_dev_test_lab.main.name
  resource_group_name = azurerm_resource_group.main.name
  policy_set_name     = "default"
  threshold           = jsonencode(["Standard_B2s", "Standard_B4ms", "Standard_D2s_v3"])
  evaluator_type      = "AllowedValuesPolicy"
  fact_data           = "LabVmSize"
}