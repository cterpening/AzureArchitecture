# Azure Sovereign Landing Zone

Pattern #247 — Deploy sovereign landing zone guardrails: resource group, Log Analytics (365-day retention), Premium Key Vault with purge protection, and an Azure Policy assignment restricting allowed regions.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for sovereign workloads |
| `azurerm_log_analytics_workspace` | 365-day audit trail retention |
| `azurerm_key_vault` | Premium KV with purge protection for CMK |
| `azurerm_subscription_policy_assignment` | Allowed locations policy (gov regions only) |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | prod |
| Workload | sovereign-lz |
| ManagedBy | Terraform |
| Owner | cloud-governance |
| CostCenter | CC-GOV-001 |
| DataClassification | Confidential |

## Notes

- Default location `usgovvirginia` — targets Azure Government Cloud
- Allowed locations policy restricts all resource deployment to US Gov regions
- Key Vault Premium tier required for HSM-backed keys (CMK)
- `purge_protection_enabled = true` prevents vault deletion for 90 days
- Bicep uses `targetScope = 'subscription'` for resource group creation
