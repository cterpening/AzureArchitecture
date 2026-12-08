# Azure Database for MySQL HA

Pattern #257 — Deploy MySQL Flexible Server with Zone-Redundant HA, geo-redundant backup, and GeneralPurpose tier.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_mysql_flexible_server` | MySQL 8.0.21, ZoneRedundant HA (zone 1 + standby zone 2) |

## Notes
- `ZoneRedundant` HA: primary in Zone 1, synchronous standby in Zone 2
- Geo-redundant backup: enables cross-region restore capability
- Failover is automatic (~60-120 seconds RTO)

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.
