# Architecture Notes: Azure Notification Hubs Mobile Push

## Design Decisions

### Namespace + Hub Hierarchy

```
Notification Hubs Namespace (nhns-*)
  └── Notification Hub (nh-*)       ← one per app (iOS + Android)
        ├── APNS credential
        ├── FCM credential
        └── Device registrations (millions)
```

One namespace can contain multiple hubs (e.g., separate hubs per app or environment). This pattern deploys one hub for the project. For multi-app scenarios, add additional `azurerm_notification_hub` resources pointing to the same namespace.

### Platform Credential Strategy

| Platform | Auth method | Notes |
|---|---|---|
| APNS (iOS) | Token-based (`.p8` key) | Preferred over certificate — no yearly expiry |
| FCM (Android) | API key (legacy) | Migrate to FCM v1 service account before June 2024 deprecation |
| WNS (Windows) | SID + secret | Not provisioned — add `wns_credential` block if needed |

### Backend Registration Pattern

Mobile SDKs must **not** hold the Notification Hub connection string. The recommended pattern:

```
Mobile App
  1. Gets device token from OS (APNS/FCM)
  2. Sends token to backend API
  3. API registers/updates installation in Notification Hubs
     (uses "hub connection string — Send only" from Key Vault)

Backend API
  → NotificationHubClient.CreateOrUpdateInstallationAsync(installation)
  → Sets tags: ["userId:abc", "platform:ios", "region:us-east"]
```

### Tag-Based Routing

| Use case | Tag expression |
|---|---|
| Send to specific user | `userId:abc123` |
| Send to iOS users in US | `platform:ios && region:us` |
| Send to premium subscribers | `tier:premium` |
| Broadcast | *(no tag expression)* |

Maximum 60 tags per device registration. Standard SKU allows tag expressions with AND/OR/NOT.

### Service Bus Integration

Push delivery results (success/failure per device) are relayed to the `push-results` Service Bus queue. A consumer (Function App or Logic App) processes the queue to:
- Increment delivery counters
- Detect stale registrations (expired tokens → auto-unregister)
- Alert on elevated failure rates

### Credential Lifecycle

```
Infrastructure deploy (Terraform)
  → Creates namespace + hub (no credentials)

Day-2 operations
  → APNS .p8 key → stored in Key Vault
  → FCM server key → stored in Key Vault
  → Terraform apply with -var flags reading from Key Vault
     (or update via Azure portal / CLI)
```

Never rotate credentials during peak traffic — schedule maintenance windows.

## Observability

- `OperationalLogs` in Log Analytics capture registration operations, send attempts, and failures.
- Metrics: `outgoing.allpns.success`, `outgoing.allpns.pnserror`, `incoming.all.failedrequests`.

Sample KQL for delivery failure rate:
```kql
AzureMetrics
| where ResourceProvider == "MICROSOFT.NOTIFICATIONHUBS"
| where MetricName in ("outgoing.allpns.success", "outgoing.allpns.pnserror")
| summarize sum(Total) by MetricName, bin(TimeGenerated, 5m)
| render timechart
```

## Security Hardening Checklist

- [ ] Store APNS keys and FCM keys in Key Vault — never in tfvars or code
- [ ] Use SAS policies with minimum permissions: `Listen` for devices, `Send` for backend
- [ ] Rotate connection strings on a 90-day schedule
- [ ] Migrate to FCM v1 service account credentials
- [ ] Enable private endpoint for Service Bus namespace (if sensitivity requires it)

## References

- [Notification Hubs push architecture](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview#architectural-overview)
- [Registration management patterns](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-registration-management)
- [Tag expressions](https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-tags-segment-push-message)
- [FCM v1 migration guide](https://learn.microsoft.com/en-us/azure/notification-hubs/firebase-migration-rest)
