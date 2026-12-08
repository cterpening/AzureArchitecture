# Azure PostgreSQL Geo-Redundant

Pattern #207 — Azure Database for PostgreSQL Flexible Server with geo-redundant backup and zone-redundant HA.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_postgresql_flexible_server` | PostgreSQL 14 Flexible Server |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.
