# Azure Kubernetes Service Workload Identity — Credential-Free K8s Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

The [transaction batch scenario](transaction-batch/) uses a dedicated federated identity to consume Service Bus Premium transfers and commit them to Azure SQL Managed Instance. Its Kubernetes drill interrupts a pod between SQL commit and queue settlement to exercise redelivery.
AKS Workload Identity eliminates the need for long-lived secrets in Kubernetes workloads by federating Kubernetes service account tokens with Azure Managed Identities. This pattern deploys an AKS cluster with OIDC issuer, workload identity, federated credentials, and Key Vault access.

## Architecture

```
Kubernetes Pod (namespace: default)
  │  ServiceAccount: workload-sa
  │  annotation: azure.workload.identity/client-id: <client-id>
  │
  ▼
AKS OIDC Issuer URL (JWT token)
  │
  ▼
Azure AD Token Exchange
  │  Federated Identity Credential validates OIDC token
  ▼
User-Assigned Managed Identity (id-aks-wi-<env>-workload)
  │  RBAC: Key Vault Secrets User
  ▼
Azure Key Vault (kv-aks-wi-<env>)
  (secrets, certificates, keys)
```

## Components

| Resource | Purpose |
|---|---|
| AKS Cluster | Managed Kubernetes with OIDC issuer + Workload Identity enabled |
| User-Assigned Identity | Managed identity receiving federated OIDC tokens |
| Federated Identity Credential | Trust relationship between OIDC issuer and managed identity |
| Key Vault (RBAC) | Secret store accessed without keys or passwords |
| Log Analytics Workspace | AKS OMS agent diagnostics, container insights |

## CAF Naming
- AKS Cluster: `aks-aks-wi-<env>`
- Identity: `id-aks-wi-<env>-workload`
- Key Vault: `kv-aks-wi-<env>`
- Log Analytics: `law-aks-wi-<env>`

## Deployment

### Terraform
```bash
cd compute/aks-workload-identity/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-aks-wi-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Configure Kubernetes Service Account
```bash
# Get credentials
az aks get-credentials --resource-group rg-aks-wi-prod --name aks-aks-wi-prod

# Create annotated service account
kubectl create serviceaccount workload-sa --namespace default
kubectl annotate serviceaccount workload-sa \
  azure.workload.identity/client-id=<workload-identity-client-id> \
  --namespace default
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | aks-wi |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-K8S-001 |
| DataClassification | Internal |

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-workload-identity/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.33 | $162.06 | $1,944.72 |
| Including example usage | $5.78 | $175.89 | $2,110.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
