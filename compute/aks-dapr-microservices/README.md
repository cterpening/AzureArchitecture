# Microservices with Dapr on AKS

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Microservices with Dapr on AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced) pattern — Azure Kubernetes Service with the Dapr extension, Service Bus pub/sub, Cosmos DB state store, Key Vault Secrets Provider, and Container Registry, all wired via managed identity RBAC.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced>
- **Article Title**: Advanced AKS microservices architecture

## Category

`compute`

## Status

✅ implemented

## Architecture Overview

- **AKS** — zone-redundant cluster (3 nodes per zone, auto-scaling), Azure CNI, Key Vault Secrets Provider add-on
- **Container Registry** (Standard SKU) — private container images; AKS kubelet has `AcrPull`
- **Service Bus Standard** — `orders` topic with `microservice-consumer` subscription for Dapr pub/sub
- **Cosmos DB Serverless** — `dapr-state` database and `statestore` container for Dapr state management
- **Key Vault** — Dapr secret store via `azureKeyvaultSecretsProvider` add-on
- **Log Analytics** — kube-apiserver and kube-controller-manager diagnostic logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| AKS Cluster | `aks-<project>-<env>-<suffix>` | Zones 1-2-3, auto-scale |
| Container Registry | `cr<project><suffix>` | Standard SKU |
| Service Bus Namespace | `sb-<project>-<env>-<suffix>` | Standard SKU |
| Cosmos DB Account | `cosmos-<project>-<suffix>` | Serverless, SQL API |
| Key Vault | `kv-<project>-<suffix>` | RBAC mode. Bicep shortens names over 24 characters using a hash of the full name. |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.ContainerService`, `Microsoft.ContainerRegistry`, `Microsoft.ServiceBus`, `Microsoft.DocumentDB`, `Microsoft.KeyVault` registered
- Dapr extension installed post-deployment: `az k8s-extension create --cluster-type managedClusters --extension-type Microsoft.Dapr`

## Usage — Terraform

```bash
cd compute/aks-dapr-microservices/terraform
terraform init
terraform plan -var="project_name=mydapr" -var="environment=dev"
terraform apply -var="project_name=mydapr" -var="environment=dev"
```

## Post-Deployment — Install Dapr

```bash
az k8s-extension create \
  --cluster-type managedClusters \
  --cluster-name <aks-name> \
  --resource-group <rg-name> \
  --name dapr \
  --extension-type Microsoft.Dapr
```

## Security Considerations

- AKS kubelet identity: `AcrPull` on ACR, `Azure Service Bus Data Owner` on SB, `Cosmos DB Built-in Data Contributor`
- Key Vault Secrets Provider uses CSI driver with secret rotation enabled
- Key Vault RBAC mode; `azureKeyvaultSecretsProvider` identity assigned `Key Vault Secrets User`
- Container images pulled without admin credentials (managed identity AcrPull)

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.53 | $472.47 | $5,669.61 |
| Including example usage | $16.00 | $486.80 | $5,841.57 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- AKS: ~$200/month for 3× D4s_v3 system nodes
- ACR Standard: ~$20/month
- Service Bus Standard: ~$10/month base
- Cosmos DB Serverless: pay-per-request

## Known Gaps

- Dapr component CRDs (StateStore, PubSub, SecretStore) not deployed — apply after cluster creation
- Workload Identity (OIDC + federated credentials) not configured — preferred over kubelet identity for fine-grained pod access
- Nginx ingress controller not configured — add via Helm after deployment

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-dapr-microservices/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
