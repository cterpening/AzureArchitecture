# AKS with Azure AI Foundry — GenAI Workloads on Kubernetes

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

The [GPU inference example](../../compute/aks-baseline/firewall-egress/gpu-inference/README.md) uses the optional GPU pool's `accelerator=nvidia-gpu` label and `nvidia.com/gpu=true:NoSchedule` taint. Its standalone private-cluster profile includes a T4 pool, driver egress rules and a CUDA inference service.

Deploys an AKS cluster integrated with **Azure AI Foundry** (Azure OpenAI + Azure AI Services) for running GenAI inference workloads on Kubernetes. The pattern supports CPU-based inference pods (calling Azure OpenAI endpoints via Workload Identity) and an optional GPU node pool for self-hosted model inference.

**Source**: [Azure OpenAI chat baseline with AKS](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone)

**Category**: ai-ml

**Status**: Implemented ✅

---

## Architecture

```
Clients → AKS Ingress
              │
     ┌────────────────────────────────────┐
     │  AKS Cluster                       │
     │  ┌──────────┐  ┌────────────────┐  │
     │  │ system   │  │ cpu-workers    │  │
     │  │ nodepool │  │ (inference)    │  │
     │  └──────────┘  └───────┬────────┘  │
     │                        │ OIDC token │
     │  ┌──────────────────────────────┐  │
     │  │ GPU nodepool (optional)      │  │
     │  │ Standard_NC6s_v3 + GPU taint│  │
     │  └──────────────────────────────┘  │
     └────────────────────────────────────┘
            │ Workload Identity (OIDC)
            ▼
     Azure OpenAI (gpt-4o + embeddings)
     ACR Premium (custom inference images)
     Key Vault (API keys, secrets)
     Log Analytics (observability)
```

### Core Components

- **AKS + OIDC Workload Identity**: Pods obtain short-lived tokens to call Azure OpenAI without API keys
- **Azure OpenAI**: Managed gpt-4o and text-embedding-3-large deployments
- **GPU Node Pool** (optional): For self-hosted ONNX/TensorRT model inference
- **ACR Premium**: Custom inference container images
- **Key Vault**: Secondary secrets (feature flags, connection strings)
- **Cilium + Azure CNI Overlay**: Scalable pod networking

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| AKS Cluster | `Microsoft.ContainerService/managedClusters` | Kubernetes for inference workloads |
| CPU Worker Node Pool | AKS node pool | Inference pods calling Azure OpenAI |
| GPU Node Pool (optional) | AKS node pool | Self-hosted model inference (NC6s_v3) |
| Azure OpenAI | `Microsoft.CognitiveServices/accounts` | Managed GPT-4o + embeddings |
| ACR Premium | `Microsoft.ContainerRegistry/registries` | Custom container images |
| Key Vault | `Microsoft.KeyVault/vaults` | Secrets management |
| Storage Account | `Microsoft.Storage/storageAccounts` | Model artifacts, prompt logs |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Cluster + OpenAI observability |

---

## Key Design Decisions

- **OIDC Workload Identity** instead of API keys — pods get short-lived tokens via federated identity
- **`Cognitive Services OpenAI User`** RBAC role granted to managed identity — minimal permissions
- GPU node pool uses `nvidia.com/gpu=true:NoSchedule` taint — only GPU-requesting pods land there
- Azure OpenAI request/response logs sent to Log Analytics for prompt auditing
- `DataClassification = "Confidential"` — AI workloads may process sensitive data

---

## Security Considerations

- **Identity**: Workload Identity (OIDC) for all pod→Azure service calls
- **Network**: Azure CNI Overlay, Cilium policy, no public cluster API
- **Secrets**: Key Vault CSI rotation every 2 minutes
- **Logging**: OpenAI Audit + RequestResponse logs for compliance

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 88% | OIDC identity, Key Vault, OpenAI audit logs |
| Reliability | 80% | Zone-redundant cluster, OpenAI managed SLA |
| Operational Excellence | 85% | Diagnostics on AKS + OpenAI |
| Performance Efficiency | 80% | GPU pool for local inference; Azure OpenAI auto-scales |
| Cost Optimization | 70% | GPU nodes expensive; disable for API-only patterns |

---

## Known Gaps

- [ ] No private endpoint for Azure OpenAI (add for network isolation)
- [ ] No prompt caching (add Azure Redis or semantic caching layer)
- [ ] GPU driver daemonset not pre-deployed (add NVIDIA device plugin helm chart)
- [ ] No content safety filter configuration (add Azure AI Content Safety)

---

## References

- [Azure OpenAI baseline landing zone](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone)
- [AKS workload identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
- [Azure OpenAI RBAC](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/role-based-access-control)
- [NVIDIA GPU on AKS](https://learn.microsoft.com/en-us/azure/aks/gpu-cluster)

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/aks-azure-ai-foundry/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $20.10 | $611.33 | $7,335.99 |
| Including example usage | $20.75 | $631.04 | $7,572.47 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
