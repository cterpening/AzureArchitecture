# Azure Firewall Manager

Pattern #201 — Centralized Azure Firewall policy management with Premium tier, threat intelligence, and Log Analytics integration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_firewall_policy` | Premium-tier firewall policy with threat intel |
| `azurerm_log_analytics_workspace` | Centralized diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Tags

All resources follow CAF tagging: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
