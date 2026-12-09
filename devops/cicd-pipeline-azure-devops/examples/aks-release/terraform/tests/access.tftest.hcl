mock_provider "azurerm" {}

run "stage_specific_readers" {
  command = plan
  variables {
    targets = {
      staging = {
        registry_id          = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-registry/providers/Microsoft.ContainerRegistry/registries/stagereg"
        kubelet_principal_id = "00000000-0000-4000-8000-000000000002"
      }
      production = {
        registry_id          = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-registry/providers/Microsoft.ContainerRegistry/registries/prodreg"
        kubelet_principal_id = "00000000-0000-4000-8000-000000000003"
      }
    }
  }
  assert {
    condition = length(azurerm_role_assignment.kubelet_pull) == 2 && alltrue([
      for stage, assignment in azurerm_role_assignment.kubelet_pull : assignment.scope == var.targets[stage].registry_id &&
      assignment.principal_id == var.targets[stage].kubelet_principal_id && assignment.role_definition_name == "AcrPull"
    ])
    error_message = "Give each kubelet pull access to its own registry."
  }
}
