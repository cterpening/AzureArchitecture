# Azure Operator Nexus

Pattern #244 — Deploy Azure Operator Nexus infrastructure components: Network Fabric Controller and Nexus bare-metal cluster for telecommunications workloads.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| ARM template (networkFabricControllers) | Nexus Network Fabric Controller |
| ARM template (NetworkCloud/clusters) | Nexus bare-metal cluster |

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
| Workload | operator-nexus |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- Azure Operator Nexus resources (`Microsoft.NetworkCloud`, `Microsoft.ManagedNetworkFabric`) are not in azurerm 3.x — ARM template used
- Requires quota approval and dedicated bare-metal hardware from Microsoft
- Designed for telco network functions (5G core, RAN, edge computing)
- Custom location must be pre-provisioned for cluster attachment
- Only available in specific regions with on-premises rack delivery
