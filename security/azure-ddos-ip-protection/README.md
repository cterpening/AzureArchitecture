# Azure DDoS IP Protection

Pattern #202 — Azure DDoS Protection Plan attached to a VNet to defend against volumetric and protocol attacks.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_network_ddos_protection_plan` | DDoS protection plan |
| `azurerm_virtual_network` | Protected VNet |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
