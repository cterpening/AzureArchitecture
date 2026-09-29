# Azure App Service Environment

Pattern #212 — Azure App Service Environment v3 (ILB) in a dedicated VNet for high-isolation web hosting.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_app_service_environment_v3` | ASEv3 with ILB |
| `azurerm_service_plan` | Isolated v2 App Service Plan |
| `azurerm_virtual_network` | Dedicated VNet with ASE subnet |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
