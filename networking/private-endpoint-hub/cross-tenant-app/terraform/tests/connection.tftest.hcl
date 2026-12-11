mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000011"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
    override_during = plan
  }
}
mock_provider "azapi" {}
variables {
  name           = "tenant-demo"
  ssh_public_key = trimspace(file("../../../../scripts/fixtures/terraform-test.pub"))
}
run "provider_private_site" {
  command = plan
  assert {
    condition = (
      one(azurerm_linux_web_app.provider).https_only && !one(azurerm_linux_web_app.provider).public_network_access_enabled &&
      !one(azurerm_private_endpoint.app.private_service_connection).is_manual_connection && length(azurerm_private_endpoint.app.private_dns_zone_group) == 1 &&
      length(azurerm_private_dns_a_record.consumer) == 0 && azurerm_private_dns_zone.apps.name == "privatelink.azurewebsites.net"
    )
    error_message = "The provider must own a private workload and its own automatically registered local endpoint."
  }
}
run "consumer_request_only" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
  }
  assert {
    condition = (
      length(azurerm_linux_web_app.provider) == 0 && length(azurerm_service_plan.provider) == 0 &&
      one(azurerm_private_endpoint.app.private_service_connection).is_manual_connection &&
      one(azurerm_private_endpoint.app.private_service_connection).private_connection_resource_id == var.provider_app.site_id &&
      one(azurerm_private_endpoint.app.private_service_connection).request_message == var.provider_app.request_message &&
      toset(one(azurerm_private_endpoint.app.private_service_connection).subresource_names) == toset(["sites"]) &&
      length(azurerm_private_endpoint.app.private_dns_zone_group) == 0 && length(azurerm_private_dns_a_record.consumer) == 0
    )
    error_message = "Consumers must request approval using the exact provider site ID and have no published app record initially."
  }
}
run "dns_approved" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
          groupIds                          = ["sites"]
          privateLinkServiceConnectionState = { status = "Approved" }
        } }] }
      }
    }
  }
  assert {
    condition     = toset(one(azurerm_private_dns_a_record.consumer).records) == toset([one(azurerm_private_endpoint.app.ip_configuration).private_ip_address]) && one(azurerm_private_dns_a_record.consumer).name == "app-provider"
    error_message = "The approved sites connection must publish only the consumer endpoint private address."
  }
}
run "dns_pending" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
          groupIds                          = ["sites"]
          privateLinkServiceConnectionState = { status = "Pending" }
        } }] }
      }
    }
  }
  expect_failures = [azurerm_private_dns_a_record.consumer[0]]
}
run "dns_rejected" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
          groupIds                          = ["sites"]
          privateLinkServiceConnectionState = { status = "Rejected" }
        } }] }
      }
    }
  }
  expect_failures = [azurerm_private_dns_a_record.consumer[0]]
}
run "dns_disconnected" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
          groupIds                          = ["sites"]
          privateLinkServiceConnectionState = { status = "Disconnected" }
        } }] }
      }
    }
  }
  expect_failures = [azurerm_private_dns_a_record.consumer[0]]
}
run "dns_wrongsite" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider-unrelated"
          groupIds                          = ["sites"]
          privateLinkServiceConnectionState = { status = "Approved" }
        } }] }
      }
    }
  }
  expect_failures = [azurerm_private_dns_a_record.consumer[0]]
}
run "reject_same_tenant" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000011"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
  }
  expect_failures = [azurerm_private_endpoint.app]
}
run "dns_wrong_group" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
    consumer_dns_record = "app-provider"
  }
  override_data {
    target          = data.azapi_resource.before_changes[0]
    override_during = plan
    values = {
      output = {
        properties = { manualPrivateLinkServiceConnections = [{ properties = {
          privateLinkServiceId              = "/subscriptions/00000000-0000-0000-0000-000000000002/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
          groupIds                          = ["scm"]
          privateLinkServiceConnectionState = { status = "Approved" }
        } }] }
      }
    }
  }
  expect_failures = [azurerm_private_dns_a_record.consumer[0]]
}
run "reject_same_subscription" {
  command = plan
  variables {
    provider_app = {
      tenant_id       = "00000000-0000-0000-0000-000000000022"
      site_id         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-svc/providers/Microsoft.Web/sites/app-provider"
      hostname        = "app-provider.azurewebsites.net"
      request_message = "Consumer request CD-42, verify endpoint ID out of band."
    }
  }
  expect_failures = [azurerm_private_endpoint.app]
}
