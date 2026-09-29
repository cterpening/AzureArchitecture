# Azure Container Registry Premium (Geo-Replication)

## Summary
Azure Container Registry (ACR) Premium SKU with geo-replication across multiple Azure regions. Includes system-assigned managed identity, disabled admin user, and diagnostic settings forwarded to Log Analytics.

## Source
[Azure Container Registry geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A single ACR Premium registry is deployed in the primary region. Replication records push the registry to secondary regions for low-latency pulls. A Log Analytics workspace captures login and repository audit events.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_container_registry` | Premium ACR with system-assigned identity |
| `azurerm_container_registry` geo-replications | Replica entries per secondary location |
| `azurerm_log_analytics_workspace` | Workspace for diagnostic logs |
| `azurerm_monitor_diagnostic_setting` | Diagnostic settings for ACR |

## Prerequisites
- Azure subscription with `Contributor` rights
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd devops/acr-premium
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add or remove `geo_replication_locations` to control replica count
- Set `admin_enabled = true` for legacy tooling (not recommended)
- Add private endpoint resources for network isolation
