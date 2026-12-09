mock_provider "azapi" {}
mock_provider "random" {}
mock_provider "azurerm" {}

run "no_destinations" {
  command = plan
  assert {
    condition     = length(azurerm_eventgrid_event_subscription.webhook) == 0 && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "By default only the gateway, topic and their supporting resources are planned."
  }
}

run "only_second_handler" {
  command = plan
  variables {
    webhook_urls      = { handler-2 = "https://second.invalid/events" }
    enable_monitoring = false
  }
  assert {
    condition = (
      keys(azurerm_eventgrid_event_subscription.webhook) == ["handler-2"] &&
      azurerm_eventgrid_event_subscription.webhook["handler-2"].name == "sub-handler-2-dev" &&
      azurerm_eventgrid_event_subscription.webhook["handler-2"].webhook_endpoint[0].url == var.webhook_urls["handler-2"] &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The second handler keeps its Azure name even when the first slot is absent."
  }
}

run "both_destinations" {
  command = plan
  variables {
    webhook_urls = {
      handler-1 = "https://first.invalid/events?unit=one"
      handler-2 = "https://second.invalid/events?unit=two"
    }
  }
  assert {
    condition = (
      length(azurerm_eventgrid_event_subscription.webhook) == 2 &&
      azurerm_eventgrid_event_subscription.webhook["handler-1"].name == "sub-handler-1-dev" &&
      alltrue([for slot, sub in azurerm_eventgrid_event_subscription.webhook : sub.webhook_endpoint[0].url == var.webhook_urls[slot]]) &&
      issensitive(var.webhook_urls) && issensitive(azurerm_eventgrid_event_subscription.webhook["handler-1"].webhook_endpoint[0].url)
    )
    error_message = "Both handlers must use the correct sensitive URL while preserving the existing subscription names."
  }
}

run "reject_http" {
  command = plan
  variables {
    webhook_urls = { handler-1 = "http://first.invalid/events" }
  }
  expect_failures = [var.webhook_urls]
}

run "reject_unknown_slot" {
  command = plan
  variables {
    webhook_urls = { handler-3 = "https://third.invalid/events" }
  }
  expect_failures = [var.webhook_urls]
}
