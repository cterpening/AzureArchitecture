# Microsoft Defender for Cloud

Pattern #203 — Security posture management and threat protection with Microsoft Defender for Cloud.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_security_center_workspace` | Log Analytics workspace assignment |
| `azurerm_security_center_contact` | Security alert contacts |
| `azurerm_log_analytics_workspace` | Centralized security logs |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
