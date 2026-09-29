# Azure App Service Autoscale

## Summary
Azure App Service (PremiumV3 Linux) with Monitor Autoscale — scales out on CPU > 70% and scales in on CPU < 30%. System-assigned managed identity and HTTPS-only enforced.

## Source
[Autoscale in Azure](https://learn.microsoft.com/en-us/azure/azure-monitor/autoscale/autoscale-overview)

## Category
web

## Status
✅ implemented

## Architecture Overview
A PremiumV3 Linux App Service plan hosts a web app. Azure Monitor Autoscale monitors `CpuPercentage` on the plan and adjusts the instance count between 1 and 10 based on load. Scale-out triggers at 70% average CPU over 5 minutes; scale-in triggers at < 30%.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_service_plan` | PremiumV3 Linux plan |
| `azurerm_linux_web_app` | App Service with system identity |
| `azurerm_monitor_autoscale_setting` | CPU-based scale out/in rules |
| `azurerm_log_analytics_workspace` | Platform logs |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd web/app-service-autoscale
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add memory-based rules with `MemoryPercentage` metric
- Add scheduled profiles for known peak hours
- Replace CPU threshold with HTTP queue length for queue-driven scaling
