# Azure Defender for Containers

Pattern #252 — Enable Microsoft Defender for Containers at subscription scope with an AKS cluster configured with the Defender (OMS agent) add-on.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_log_analytics_workspace` | Defender telemetry |
| `azurerm_security_center_subscription_pricing` | Enables Defender for Containers tier |
| `azurerm_kubernetes_cluster` | AKS with `microsoft_defender` add-on |

## Notes
- Defender for Containers provides runtime threat detection, vulnerability assessment, and compliance
- `microsoft_defender` block on AKS deploys the Defender DaemonSet (Defender agent)
- Subscription pricing must be enabled (`Standard` tier) for full protection

Set `enable_monitoring = false` to skip additional AKS diagnostic settings. Defender keeps its workspace and sensor integration in both modes. Terraform retains the existing workspace through an explicit state-address move.
