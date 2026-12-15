# Azure Kubernetes Service with KEDA Autoscaling

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Event-driven autoscaling for containerised workloads on AKS using the **Kubernetes Event-Driven Autoscaler (KEDA)**. KEDA scales deployments to zero when queues are empty and ramps up pods in response to queue depth, blob counts, or other event sources — reducing cost while handling burst loads seamlessly.

## Source Reference

- [KEDA on Azure Kubernetes Service](https://learn.microsoft.com/en-us/azure/aks/keda-about)
- [Scaling workloads with KEDA](https://learn.microsoft.com/en-us/azure/aks/keda-deploy-add-on-arm)

## Category

`compute`

## Status

✅ Implemented

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                        AKS Cluster                              │
│  ┌─────────────────┐   ┌─────────────────────────────────────┐ │
│  │  System Node     │   │  Workload Node Pool (min 0)         │ │
│  │  Pool            │   │  ┌──────────────────────────────┐   │ │
│  │  (kube-system)   │   │  │ KEDA ScaledObject            │   │ │
│  │                  │   │  │ ┌──────────┐  ┌───────────┐  │   │ │
│  │  KEDA Operator  │   │  │ │  Pod 1   │  │   Pod N   │  │   │ │
│  │  running here   │   │  │ └──────────┘  └───────────┘  │   │ │
│  └─────────────────┘   │  └──────────────────────────────┘   │ │
│                         └─────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
         │  polls queue depth / blob count
         ▼
┌──────────────────────┐     ┌───────────────────────┐
│  Service Bus Queue   │     │  Storage Account      │
│  (workload-tasks)    │     │  (tasks container)    │
└──────────────────────┘     └───────────────────────┘
         │ RBAC: Data Receiver         │ RBAC: Blob Data Reader
         └─────────────────────────────┘
                     ▲
              AKS Kubelet MSI
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Cluster logs and KEDA metrics |
| `azurerm_container_registry` | Private image registry |
| `azurerm_kubernetes_cluster` | AKS cluster with KEDA add-on enabled |
| `azurerm_kubernetes_cluster_node_pool` (workload) | Separate user node pool, scales to zero |
| `azurerm_servicebus_namespace` + queue | KEDA Service Bus scaler trigger source |
| `azurerm_storage_account` + container | KEDA blob count scaler trigger source |
| `azurerm_key_vault` | Secret store via Secrets Store CSI Driver |
| `azurerm_monitor_diagnostic_setting` (×2) | Diagnostics for AKS and Service Bus |
| `azurerm_role_assignment` (×3) | AcrPull, Service Bus Data Receiver, Storage Blob Data Reader |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- `Microsoft.ContainerService` RP registered

## Usage

### Terraform

```hcl
# terraform.tfvars
project_name       = "kedademo"
environment        = "dev"
location           = "eastus"
system_node_count  = 3
workload_max_nodes = 10
```

```bash
cd compute/aks-keda-autoscaling/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-kedademo-dev --location eastus
az deployment group create \
  --resource-group rg-kedademo-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=kedademo environment=dev
```

## KEDA ScaledObject Example

After cluster deployment, apply a `ScaledObject` to scale your deployment against the Service Bus queue:

```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: workload-scaler
  namespace: default
spec:
  scaleTargetRef:
    name: workload-deployment
  minReplicaCount: 0
  maxReplicaCount: 10
  triggers:
    - type: azure-servicebus
      metadata:
        namespace: <service-bus-namespace>
        queueName: workload-tasks
        messageCount: "5"
      authenticationRef:
        name: keda-sb-trigger-auth
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `location` | `eastus` | Azure region |
| `system_node_count` | `3` | System pool node count |
| `workload_max_nodes` | `10` | Workload pool maximum nodes |
| `workload_vm_size` | `Standard_D4s_v3` | Workload pool VM SKU |

## Operational Considerations

- **Scale-to-zero**: The workload node pool starts with `min_count = 0`; AKS Cluster Autoscaler removes nodes when no workload pods are scheduled.
- **KEDA operator placement**: KEDA operator pods run on the system node pool and are never scaled to zero.
- **Trigger authentication**: Use KEDA `TriggerAuthentication` with pod-managed identity (workload identity) instead of connection strings for production.
- **Polling interval**: Default KEDA polling interval is 30 seconds; adjust `pollingInterval` in `ScaledObject` for latency-sensitive workloads.
- **Node pool taints**: Consider adding a taint to the workload node pool so only KEDA-scaled workloads are scheduled there.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $20.14 | $612.63 | $7,351.53 |
| Including example usage | $20.60 | $626.69 | $7,520.30 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- KEDA itself is free; cost savings come from scale-to-zero during idle periods.
- Scale-to-zero means node pool VM costs drop to zero when no messages are in the queue.
- Service Bus Standard tier has per-operation pricing; use Premium for dedicated capacity requirements.

## Security Considerations

- No connection strings stored; MSI-based RBAC grants `Azure Service Bus Data Receiver` and `Storage Blob Data Reader`.
- Key Vault integration via Secrets Store CSI Driver with secret rotation.
- Container Registry admin access is disabled; AKS pulls via `AcrPull` role assignment.

## Known Limitations

- `workload_autoscaler_profile` with `keda_enabled` requires AKS API version ≥ 2023-01-02-preview in the Terraform provider.
- KEDA `ScaledJob` for batch workloads is a Kubernetes-layer resource (not Terraform-managed).

## Next Steps

1. Deploy a sample workload and `ScaledObject` using the example YAML above.
2. Enable [KEDA HTTP Add-on](https://github.com/kedacore/http-add-on) for HTTP-based scaling.
3. Integrate Azure Monitor workbooks to visualise queue depth vs replica count.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-keda-autoscaling/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
