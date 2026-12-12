mock_provider "azurerm" {}
mock_provider "random" {}
variables {
  project_name                 = "dispatch"
  agent_public_key_certificate = "Y2VydGlmaWNhdGU="
}

run "optional" {
  command = plan
  assert {
    condition     = length(azurerm_kubernetes_flux_configuration.adaptive) == 0
    error_message = "Arc onboarding must require opt-in for adaptive app delivery."
  }
}

run "pinned_release" {
  command = plan
  variables {
    adaptive_delivery = {
      repository = "https://github.com/example/adaptive", commit = "0123456789012345678901234567890123456789",
      path       = "./releases/edge", namespace = "dispatch"
    }
  }
  assert {
    condition = (
      one(azurerm_kubernetes_flux_configuration.adaptive[0].git_repository).reference_value == var.adaptive_delivery.commit &&
      one(azurerm_kubernetes_flux_configuration.adaptive[0].git_repository).reference_type == "commit" &&
      azurerm_kubernetes_flux_configuration.adaptive[0].scope == "namespace" &&
      alltrue([for k in azurerm_kubernetes_flux_configuration.adaptive[0].kustomizations : !k.garbage_collection_enabled]) &&
      one([for k in azurerm_kubernetes_flux_configuration.adaptive[0].kustomizations : k if k.name == "application"]).depends_on == tolist(["platform"])
    )
    error_message = "Pin the commit, preserve durable state and order application reconciliation after the platform."
  }
}
