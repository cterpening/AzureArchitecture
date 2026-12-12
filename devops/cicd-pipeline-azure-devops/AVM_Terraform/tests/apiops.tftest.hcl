mock_provider "time" {}
mock_provider "azapi" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "random" {}

variables {
  environment        = "dev"
  project_name       = "audit"
  sql_admin_password = format("Mock!%s", sha256("offline-test"))
}

run "tenant_certificate_only" {
  command = plan
  override_resource {
    target          = azurerm_resource_group.main
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/audit" }
  }
  override_resource {
    target          = random_string.unique
    override_during = plan
    values          = { result = "pilot1" }
  }
  variables {
    m365_certificate_reader = {
      principal_id = "00000000-0000-0000-0000-000000000009"
      secret_name  = "tenant-certificate"
    }
  }
  assert {
    condition = (
      azurerm_role_assignment.m365_certificate_reader[0].principal_id == var.m365_certificate_reader.principal_id &&
      azurerm_role_assignment.m365_certificate_reader[0].principal_type == "ServicePrincipal" &&
      azurerm_role_assignment.m365_certificate_reader[0].role_definition_name == "Key Vault Secrets User" &&
      endswith(azurerm_role_assignment.m365_certificate_reader[0].scope, "/providers/Microsoft.KeyVault/vaults/${local.key_vault_name}/secrets/tenant-certificate")
    )
    error_message = "Use the environment's service principal and certificate reader role."
  }
}

run "no_apiops_grants_by_default" {
  command = plan
  assert {
    condition     = length(azurerm_role_assignment.m365_certificate_reader) == 0
    error_message = "Grant certificate read access only on explicit opt-in."
  }
  assert {
    condition     = length(azurerm_role_assignment.apiops_reader) + length(azurerm_role_assignment.apiops_publisher) == 0
    error_message = "The existing application starter must omit APIOps grants by default."
  }
}

run "extraction_only" {
  command = plan
  variables {
    apiops_access = {
      service_name = "source-apim"
      principal_id = "00000000-0000-0000-0000-000000000008"
      mode         = "extract"
    }
  }
  assert {
    condition     = azurerm_role_assignment.apiops_reader[0].role_definition_name == "Reader" && length(azurerm_role_definition.apiops_publisher) == 0 && length(azurerm_role_assignment.apiops_publisher) == 0
    error_message = "Extractors need reader access at the service and no writer role."
  }
}

run "publish_limited_api_resources" {
  command = plan
  variables {
    apiops_access = {
      service_name = "target-apim"
      principal_id = "00000000-0000-0000-0000-000000000009"
      mode         = "publish"
    }
  }
  assert {
    condition = azurerm_role_assignment.apiops_publisher[0].principal_id == var.apiops_access.principal_id && (
      one(one(azurerm_role_definition.apiops_group_lookup[0].permissions).actions) == "Microsoft.Resources/subscriptions/resourceGroups/read"
      ) && (
      toset(one(azurerm_role_definition.apiops_publisher[0].permissions).actions) == toset([
        "Microsoft.ApiManagement/service/apis/write",
        "Microsoft.ApiManagement/service/apis/operations/write",
        "Microsoft.ApiManagement/service/apis/policies/write",
      ])
    )
    error_message = "The publishing principal needs only API, operation and API policy writes."
  }
}

run "invalid_grant" {
  command = plan
  variables {
    apiops_access = {
      service_name = "target-apim"
      principal_id = "00000000-0000-0000-0000-000000000009"
      mode         = "owner"
    }
  }
  expect_failures = [var.apiops_access]
}
