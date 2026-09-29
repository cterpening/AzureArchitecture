# Azure Service Bus Geo-DR

Pattern #215 — Azure Service Bus Premium with Geo-Disaster Recovery pairing across two regions.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_servicebus_namespace` (primary) | Premium namespace — East US 2 |
| `azurerm_servicebus_namespace` (secondary) | Premium namespace — West US 2 |
| `azurerm_servicebus_namespace_disaster_recovery_config` | Geo-DR alias |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
