mock_provider "azurerm" {}
variables {
  name                = "pilot-terminal"
  resource_group_name = "pilot"
  location            = "eastus"
  issuer              = "https://eastus.oic.prod-aks.azure.com/example/cluster/"
}
run "service_account" {
  command = plan
  assert {
    condition = (
      azurerm_federated_identity_credential.terminal.subject == "system:serviceaccount:zos-pilot:terminal" &&
      one(azurerm_federated_identity_credential.terminal.audience) == "api://AzureADTokenExchange" &&
      azurerm_federated_identity_credential.terminal.issuer == var.issuer
    )
    error_message = "Bind only the named terminal service account in the chosen AKS cluster."
  }
}
run "insecure_issuer" {
  command = plan
  variables { issuer = "http://issuer.example/" }
  expect_failures = [var.issuer]
}
