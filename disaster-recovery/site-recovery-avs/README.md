# Azure Site Recovery for AVS

Pattern #241 — Deploy Azure Site Recovery infrastructure (RSV, replication policy, fabrics, protection containers, and container mapping) for disaster recovery of AVS VMware workloads to a secondary region.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` (primary) | Primary region container |
| `azurerm_resource_group` (secondary) | DR target region container |
| `azurerm_recovery_services_vault` | RSV in secondary region for ASR |
| `azurerm_site_recovery_replication_policy` | VMware replication policy (24h retention, 1h app-consistent) |
| `azurerm_site_recovery_fabric` × 2 | ASR fabric for primary and secondary regions |
| `azurerm_site_recovery_protection_container` × 2 | Protection containers in each fabric |
| `azurerm_site_recovery_protection_container_mapping` | Maps primary → secondary with replication policy |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | asr-avs |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- AVS workloads use the VMware Site Recovery Manager (SRM) integration with ASR
- AVS private cloud must be provisioned separately (see pattern #233)
- `application_consistent_snapshot_frequency_in_minutes = 60` ensures hourly VSS-consistent points
- Individual VM protection is configured via SRM within the AVS portal after infrastructure setup
