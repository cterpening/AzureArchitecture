# Azure Data Explorer

Pattern #226 — Azure Data Explorer (ADX) cluster with telemetry database for high-throughput analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kusto_cluster` | ADX cluster (Dev No SLA SKU) |
| `azurerm_kusto_database` | Telemetry database (7d hot cache, 30d soft-delete) |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
