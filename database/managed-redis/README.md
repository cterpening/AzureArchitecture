# Pattern #95 — Azure Managed Redis

## Overview

Deploys a **Premium Azure Cache for Redis** with private network access, system-assigned managed identity, and full observability via Log Analytics. The cache is isolated behind a private endpoint, with no public network access, meeting enterprise security and compliance requirements.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Virtual Network | `vnet-<project>-<suffix>` | Network isolation |
| Subnet | `snet-redis` | Private endpoint host |
| Azure Cache for Redis | `redis-<project>-<suffix>` | Premium Redis cache |
| Private Endpoint | `pe-redis-<project>-<suffix>` | Private connectivity |
| Diagnostic Setting | `diag-redis-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Terraform >= 1.3 or Azure CLI / Bicep toolchain
- Resource provider `Microsoft.Cache` registered

## Usage — Terraform

```hcl
module "managed_redis" {
  source       = "./database/managed-redis"
  project_name = "myapp"
  environment  = "prod"
  location     = "eastus"
  capacity     = 1
  owner        = "platform-team"
  cost_center  = "CC-1234"
}
```

```bash
terraform init
terraform plan -var="project_name=myapp" -var="owner=platform-team" -var="cost_center=CC-1234"
terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-myapp-prod --location eastus
az deployment group create \
  --resource-group rg-myapp-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myapp owner=platform-team costCenter=CC-1234
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `capacity` | number | `1` | Redis Premium cache capacity units |
| `vnet_cidr` | string | `10.0.0.0/16` | VNet address space |
| `redis_subnet_cidr` | string | `10.0.1.0/24` | Subnet CIDR for private endpoint |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `redis_hostname` | Redis cache hostname |
| `redis_ssl_port` | Redis SSL port number |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Security Notes

- Public network access is **disabled**; all connectivity is via private endpoint.
- Non-SSL port is **disabled**; TLS 1.2 minimum is enforced.
- System-assigned managed identity is enabled for future Key Vault integration.
- Data Classification tag is set to **Confidential**.

## Cost Considerations

The Premium P1 SKU (capacity=1) is approximately **$0.554/hour** in East US. Adjust `capacity` for throughput needs. Private endpoints incur additional hourly charges (~$0.01/hour per endpoint).
