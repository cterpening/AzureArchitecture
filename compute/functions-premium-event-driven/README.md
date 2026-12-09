# Azure Functions Premium — Event-Driven Serverless

## Overview

Production-grade serverless compute using **Azure Functions Premium (Elastic Premium) plan** with VNet integration, no cold starts, and Service Bus queue triggers. Premium plan eliminates cold start latency, enables VNet integration for private resource access, and supports larger instances (up to 14 GB RAM) compared to Consumption plan.

## Source Reference

- [Azure Functions Premium plan](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan)
- [Azure Functions VNet integration](https://learn.microsoft.com/en-us/azure/azure-functions/functions-networking-options)
- [Service Bus trigger for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-service-bus-trigger)

## Category

`compute`

## Status

✅ Implemented

## Architecture Overview

```
Service Bus Queue (work-queue)
        │  trigger (ServiceBus extension)
        ▼
Azure Functions Premium EP1
  func-{name} (Linux/Node 24)
  • Always-on (no cold start)
  • VNet integrated → snet-functions
  • MSI: Azure Service Bus Data Receiver
  • App Insights → Log Analytics

Storage Account ← Functions runtime (bindings, durable state)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Function and plan metrics |
| `azurerm_application_insights` | Distributed tracing, live metrics |
| `azurerm_storage_account` | Functions runtime state |
| `azurerm_virtual_network` + delegation subnet | VNet integration |
| `azurerm_servicebus_namespace` + queue | Service Bus trigger source |
| `azurerm_service_plan` (EP1) | Elastic Premium plan — no cold start |
| `azurerm_linux_function_app` | Function app with MSI and VNet |
| `azurerm_role_assignment` (SB Data Receiver) | MSI trigger auth |
| `azurerm_monitor_diagnostic_setting` | FunctionAppLogs → Log Analytics |

## Usage

```bash
cd compute/functions-premium-event-driven
terraform init
terraform apply -var project_name=myfunction -var environment=dev
```

Deploy function code:
```bash
func azure functionapp publish func-myfunction-dev-<suffix>
```

## Consumption vs Premium

| Feature | Consumption | Premium EP1 |
|---|---|---|
| Cold start | Yes (up to 10s) | **No** (always warm) |
| Max timeout | 10 min | Unlimited |
| VNet integration | No | **Yes** |
| Max instances | 200 | 100 |
| Min instances | 0 | 1 |
| Cost model | Per-execution | Per-vCPU-second |

## Security Considerations

- MSI-based Service Bus connection (`__fullyQualifiedNamespace` pattern) — no connection strings.
- VNet subnet delegation enables private resource access without public endpoints.
- `https_only = true` enforced.
- Use `always_on = true` (Premium) to keep warm instances for low-latency response.

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.
