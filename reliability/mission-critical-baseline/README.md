# Azure Mission-Critical Baseline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Azure Mission-Critical Baseline](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro) reference architecture — a highly available, globally distributed workload pattern using multi-region AKS stamps, Azure Front Door with WAF, Cosmos DB with zone-redundant failover, Event Hubs for health signaling, and Key Vault for secrets management.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro>
- **Article Title**: Mission-critical baseline architecture on Azure

## Category

`reliability`

## Status

✅ implemented

## Architecture Overview

The pattern provides a foundation for workloads with extreme reliability requirements (99.99%+):

- **Azure Front Door Premium** — global anycast load balancer with built-in WAF (Prevention mode, ManagedDefaultRuleSet v1.0)
- **Multi-region AKS stamps** — independent primary and secondary AKS clusters across two regions, both zone-redundant with auto-scaling
- **Azure Cosmos DB** — globally distributed SQL API database with zone-redundant replication across both regions
- **Azure Event Hubs** — health event streaming bus with 4 partitions and 7-day retention
- **Azure Key Vault** (Premium SKU) — secrets and key management with purge protection and network deny-all default
- **Log Analytics Workspace** — centralised observability with diagnostic settings on all resources

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Groups | `rg-<project>-primary/secondary/global-<suffix>` | 3 separate RGs |
| Front Door Profile | `afd-<project>-<suffix>` | Premium SKU |
| Front Door Endpoint | `fde-<project>-<suffix>` | Anycast endpoint |
| WAF Policy | `waf<project><suffix>` | Prevention, DRS 1.0 |
| AKS Cluster (primary) | `aks-<project>-primary-<suffix>` | Zones 1-2-3 |
| AKS Cluster (secondary) | `aks-<project>-secondary-<suffix>` | Zones 1-2-3 |
| Cosmos DB Account | `cosmos-<project>-<suffix>` | Multi-region |
| Event Hubs Namespace | `evhns-<project>-<suffix>` | Standard, 2 CU |
| Key Vault | `kv-<project>-<suffix>` | Premium, purge-protected |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Azure CLI ≥ 2.50 with `az bicep` extension
- Terraform ≥ 1.0
- Contributor + User Access Administrator on the subscription (for RBAC assignments)
- `Microsoft.ContainerService`, `Microsoft.DocumentDB`, `Microsoft.EventHub`, `Microsoft.Cdn`, `Microsoft.Network`, `Microsoft.KeyVault` resource providers registered

## Usage — Terraform

```bash
cd reliability/mission-critical-baseline
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=mymission" -var="environment=prod"
terraform -chdir=terraform apply -var="project_name=mymission" -var="environment=prod"
```

## Usage — Bicep

```bash
az group create --name rg-mymission-prod --location eastus
az deployment group create \
  --resource-group rg-mymission-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=mymission environment=prod
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `secondary_location` | `westus2` | Secondary region |
| `aks_node_count` | `3` | Nodes per stamp |
| `aks_vm_size` | `Standard_D4s_v3` | Node VM size |
| `cosmos_consistency_level` | `Session` | Cosmos consistency |
| `log_retention_days` | `90` | Log retention (days) |

## Security Considerations

- Key Vault uses **network deny-all** default ACL; only Azure services bypass applies
- AKS uses system-assigned managed identity; kubelet identity is granted Key Vault reader
- WAF in Prevention mode blocks OWASP Top-10 via managed rule set
- All diagnostic logs are shipped to central Log Analytics

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $53.76 | $1,635.24 | $19,622.88 |
| Including example usage | $54.17 | $1,647.77 | $19,773.18 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Front Door Premium: ~$35/month base + data transfer
- Two AKS clusters (3× D4s_v3 each): ~$600/month per stamp at list price
- Cosmos DB serverless: pay-per-request
- Key Vault Premium: ~$1/10,000 operations

## Local Terraform checks

Run these commands from this starter directory. Both test cases use mock providers and plan only.

```sh
terraform -chdir=terraform init -backend=false -input=false
terraform -chdir=terraform validate
terraform -chdir=terraform test -verbose
```

The tests check the workspace, both AKS monitoring agents and three diagnostic settings with monitoring enabled and disabled. The plans use Terraform 1.13.5 and AzureRM 5.16.0. Both clusters explicitly select manual node provisioning, and the vault keeps access policy authorization for the primary AKS identity. Both plans exclude `azurerm_key_vault_access_policy.aks_primary` because the mock returns an empty kubelet identity list for a system-assigned AKS cluster. The production policy reads the primary cluster’s kubelet object ID. Whole-configuration validation includes the policy. Confirm its effective permissions in an authorized Azure deployment.

## Known Gaps

- Private ingress (Application Gateway per stamp) not included — extend with `azurerm_application_gateway` per stamp
- AKS Network Policy and Pod Identity not configured — add Calico or Azure NPM separately
- Workload identity federation not configured — extend with `azurerm_federated_identity_credential`

## Next Steps

1. Add Application Gateway per stamp and wire to Front Door origin group
2. Configure workload identity for pod-level Key Vault access
3. Deploy sample application using Helm charts targeting each stamp

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). After initialization, run `python scripts/avm_terraform_plans.py reliability/mission-critical-baseline/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/mission-critical-baseline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
