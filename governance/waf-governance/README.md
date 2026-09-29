# Azure Well-Architected Governance

Pattern #246 — Deploy WAF governance infrastructure: Log Analytics workspace (90-day retention), Monitor Action Group, and diagnostic settings for ongoing assessment telemetry.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | WAF assessment data (90-day retention) |
| `azurerm_monitor_action_group` | Alert routing for WAF findings |
| `azurerm_monitor_diagnostic_setting` | Metrics export to Log Analytics |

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
| Workload | waf-governance |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Azure Advisor recommendations stream to Log Analytics via Azure Monitor diagnostics
- Management Group policy assignment (count=0 by default) — set count=1 and provide a real management group ID
- WAF assessment itself is performed via the Azure Advisor WAF tab or `az advisor assessment` CLI
- Extend with Azure Security Center integration and Workbooks for WAF dashboards
