# Azure Notification Hubs Mobile Push

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview

Fan-out mobile push notification delivery using **Azure Notification Hubs** — a multi-platform push engine that abstracts Apple Push Notification Service (APNS), Firebase Cloud Messaging (FCM), and other platform notification services (PNS) behind a single API. Backend services send one notification to Notification Hubs; it delivers to millions of devices across iOS and Android simultaneously.

## Source Reference

- [Azure Notification Hubs overview](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview)
- [Notification Hubs architecture](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview#architectural-overview)

## Category

`integration`

## Status

✅ Implemented

## Architecture Overview

```
Mobile App (iOS / Android)
    │ register device token
    ▼
Azure Notification Hubs
  ┌─────────────────────────────────────────┐
  │  Namespace: nhns-{name}                 │
  │  Hub: nh-{name}                         │
  │                                         │
  │  Platform Credentials:                  │
  │  ├── APNS (iOS) — token-based auth      │
  │  └── FCM  (Android) — API key           │
  └──────────────┬──────────────────────────┘
                 │ routes to platform PNS
        ┌────────┴─────────┐
        ▼                  ▼
   Apple APNS           Google FCM
   (iOS devices)      (Android devices)

Backend Service
    │ send notification via SDK / REST
    ▼
Notification Hubs → fan-out to all registered devices
                       │ delivery results
                       ▼
               Service Bus Queue (push-results)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Operational logs and metrics |
| `azurerm_notification_hub_namespace` (Standard) | Namespace container for hubs |
| `azurerm_notification_hub` | Hub with optional APNS + FCM credentials |
| `azurerm_servicebus_namespace` | Relay for push delivery results |
| `azurerm_servicebus_queue` (push-results) | Async delivery feedback queue |
| `azurerm_monitor_diagnostic_setting` | Hub metrics → Log Analytics. Optional namespace OperationalLogs → storage |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- APNS: Apple Developer account with `.p8` key file
- FCM: Firebase project with server key (legacy) or service account (FCM v1)

## Usage

### Terraform (infrastructure only — no credentials)

```bash
cd integration/notification-hubs-mobile-push/terraform
terraform init
terraform apply -var project_name=myapp -var environment=prod
```

### Terraform (with APNS + FCM credentials)

```hcl
# terraform.tfvars  — do not commit!
apns_bundle_id        = "com.mycompany.myapp"
apns_key_id           = "ABCDE12345"
apns_team_id          = "TEAM123456"
apns_token            = "<contents of .p8 key file>"
apns_application_mode = "Production"

gcm_api_key = "<Firebase server key>"
```

### Send a notification (SDK)

```csharp
// Install: Azure.Messaging.NotificationHubs (preview)
var client = new NotificationHubClient("<connection-string>", "<hub-name>");

// Send to all iOS + Android devices
await client.SendNotificationAsync(
    Notification.CreateFcmV1Notification(
        JsonSerializer.Serialize(new { message = new { notification = new { title = "Hello", body = "World" } } })
    )
);
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `sku_name` | `Standard` | `Free` (1M pushes/month) or `Standard` |
| `apns_*` | `""` | APNS credentials (leave empty to skip) |
| `gcm_api_key` | `""` | FCM API key (leave empty to skip) |

## Operational Considerations

- **Credential storage**: APNS keys and FCM API keys are sensitive. Store them in Key Vault and inject at deploy time via `-var` rather than committing to tfvars files.
- **Registration management**: Device registrations (device token → hub) should be managed server-side via an installation backend (Function App or API endpoint) to avoid exposing connection strings to mobile clients.
- **Tag expressions**: Notification Hubs supports routing by tags (e.g., `userId:abc123`, `topic:sports`) and tag expression ANDs/ORs for segmented delivery.
- **FCM v1 migration**: Google deprecated the legacy FCM HTTP API in June 2024. Use FCM v1 service account credentials (`gcm_credential` block in Terraform accepts the legacy key for now — plan to migrate).
- **Standard SKU**: Required for custom routing rules, telemetry, and more than 1M pushes/month.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.90 | $209.81 | $2,517.74 |
| Including example usage | $7.35 | $223.61 | $2,683.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Tier | Included pushes | Cost |
|---|---|---|
| Free | 1M/month | $0 |
| Standard | 10M/month base | ~$10/month + $1 per additional million |

Standard also includes push telemetry and per-message delivery status.

## Security Considerations

- APNS `.p8` keys and FCM keys are `sensitive = true` in Terraform — not shown in plan/apply output.
- Never include these credentials in source control; use Key Vault references or CI/CD secret variables.
- Connection strings generated by the namespace should be rotated periodically.
- Use **SAS policies** with minimum permissions: `Listen` for device SDKs, `Send` for backend services, `Manage` only for admin tooling.

## Next Steps

1. Build an installation backend (Azure Function) to register/update device tokens server-side.
2. Migrate FCM credentials to FCM v1 (service account JSON) via Azure portal → Hub → Apple/Google settings.
3. Implement per-user tag registration for targeted push delivery.
4. Enable push telemetry and route delivery results to the `push-results` Service Bus queue.

Namespace operational logs require an existing same-region storage account. Supply its resource ID with `namespace_log_storage_account_id` (Terraform) or `namespaceLogStorageAccountId` (Bicep). Hub metrics continue to use the diagnostics workspace. [Microsoft monitoring guidance](https://learn.microsoft.com/azure/notification-hubs/monitor-notification-hubs)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.NotificationHubs/namespaces.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.NotificationHubs/namespaces. A messaging namespace module cannot implement the platform-specific push configurations.
