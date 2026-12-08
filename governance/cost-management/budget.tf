data "azurerm_subscription" "current" {}

resource "azurerm_consumption_budget_resource_group" "monthly" {
  name              = "budget-${var.workload}-${var.environment}-monthly"
  resource_group_id = azurerm_resource_group.main.id

  amount     = var.monthly_budget_amount
  time_grain = "Monthly"

  time_period {
    start_date = "${formatdate("YYYY-MM", timestamp())}-01T00:00:00Z"
    end_date   = "2030-12-01T00:00:00Z"
  }

  lifecycle {
    ignore_changes = [time_period[0].start_date]
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = [var.budget_alert_email]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Actual"
    contact_emails = [var.budget_alert_email]
  }
}
