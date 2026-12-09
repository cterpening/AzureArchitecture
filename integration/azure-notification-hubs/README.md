# Azure Notification Hubs

Pattern #216 — Azure Notification Hubs for multi-platform push notifications at scale.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_notification_hub_namespace` | Notification Hub namespace (Free) |
| `azurerm_notification_hub` | Notification Hub |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.NotificationHubs/namespaces.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.NotificationHubs/namespaces. Service Bus cannot implement the original Notification Hubs registration model.
