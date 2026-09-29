# Azure Arc-enabled Data Services

Pattern #234 — Deploy an Azure Arc Data Controller and Log Analytics workspace supporting Arc SQL Managed Instance and Arc-enabled PostgreSQL on any Kubernetes cluster.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Monitoring for Arc data services |
| ARM template deployment | Arc Data Controller (AzureArcData/dataControllers) |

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
| Workload | arc-data |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Requires an Arc-enabled Kubernetes cluster with a Custom Location pre-provisioned
- The `azurerm_arc_kubernetes_cluster` resource in 3.x requires a real agent certificate — ARM template used instead
- Supports indirect and direct connectivity modes
- Arc SQL Managed Instance and Arc PostgreSQL run as pods in the target Kubernetes cluster
