# Azure Monitor SIEM (Microsoft Sentinel)

Pattern #251 — Deploy Microsoft Sentinel on a Log Analytics workspace with 90-day retention for cloud-native SIEM and SOAR.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_log_analytics_workspace` | Sentinel data store (90-day retention) |
| `azurerm_sentinel_log_analytics_workspace_onboarding` | Enables Sentinel on the workspace |

## Notes
- Sentinel is enabled by onboarding a Log Analytics workspace
- Data connectors (Azure AD, Office 365, Azure Activity) added post-deployment
- Analytics rules and playbooks configured through Sentinel portal
