mock_provider "azurerm" {}

variables {
  admin_password = "Mock-Test-Only-123!"
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}


run "controlled_research_export" {
  command = plan
  variables {
    research_export = jsondecode(file("../research/profile.example.json"))
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.research_export) == 1 &&
      length(jsondecode(azurerm_resource_group_template_deployment.research_export[0].template_content).variables.grants) == 9
    )
    error_message = "The approved research profile must contain distinct container-scoped roles."
  }
}

run "reject_shared_reviewer_and_publisher" {
  command = plan
  variables {
    research_export = merge(jsondecode(file("../research/profile.example.json")), {
      principals = merge(jsondecode(file("../research/profile.example.json")).principals, {
        publisher = jsondecode(file("../research/profile.example.json")).principals.reviewer
      })
    })
  }
  expect_failures = [var.research_export]
}
