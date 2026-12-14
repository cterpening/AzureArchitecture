# Azure Notification Hubs

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #216 — Azure Notification Hubs for multi-platform push notifications at scale.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_notification_hub_namespace` | Notification Hub namespace (Free) |
| `azurerm_notification_hub` | Notification Hub |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.NotificationHubs/namespaces.

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.NotificationHubs/namespaces. Service Bus cannot implement the original Notification Hubs registration model.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
