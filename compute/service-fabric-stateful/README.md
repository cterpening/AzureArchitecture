# Azure Service Fabric Stateful Microservices

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Overview

**Azure Service Fabric** managed cluster for stateful microservices and actor-model workloads where service state must survive process restarts. Service Fabric's Reliable Services and Reliable Actors provide built-in state replication across cluster nodes — no external state store required for many workloads.

## Source Reference

- [Azure Service Fabric overview](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-overview)
- [Reliable Services](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-reliable-services-introduction)
- [Service Fabric vs Kubernetes](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-overview#service-fabric-compared-and-contrasted-with-aks)

## Category

`compute`

## Status

✅ Implemented

## Architecture Overview

```
Service Fabric Cluster (Silver reliability — 5 seed nodes)
  ├── Primary Node Type (5× Standard_D2s_v3)
  │     Reliable Services (stateful + stateless)
  │     Reliable Actors (virtual actor model)
  │
  ├── Cluster Certificate → Key Vault (self-signed)
  │     ClusterProtectionLevel: EncryptAndSign
  │
  └── Diagnostics → Storage Account (WAD tables/blobs)

Management endpoint: https://sf-{name}.{region}.cloudapp.azure.com:19080
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Cluster event logs |
| `azurerm_key_vault` + certificate | Self-signed cluster certificate |
| `azurerm_storage_account` | WAD (Windows Azure Diagnostics) storage |
| `azurerm_service_fabric_cluster` | SF cluster — Silver reliability, Automatic upgrades |

## Prerequisites

- Terraform ≥ 1.0
- `Microsoft.ServiceFabric` RP registered
- For actual VM provisioning: VMSS must be deployed separately (Terraform `azurerm_windows_virtual_machine_scale_set` linked to the cluster via `extension` `ServiceFabricNode`)

> **Note**: The `azurerm_service_fabric_cluster` resource provisions the *management cluster endpoint and configuration* — VMs are provisioned separately via VMSS. See [Service Fabric VMSS setup](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-cluster-creation-via-arm).

## Reliability Levels

| Level | Min seed nodes | Use case |
|---|---|---|
| Bronze | 3 | Dev/test only |
| **Silver** | **5** | Production (most workloads) |
| Gold | 7 | High-value production |
| Platinum | 9 | Carrier-grade |

## When to use Service Fabric vs AKS vs Container Apps

| Scenario | Best choice |
|---|---|
| Stateful services, actor model, low-latency state | **Service Fabric** |
| Containerised microservices, Kubernetes ecosystem | AKS |
| Event-driven, scale-to-zero, simpler ops | Container Apps |
| One-shot jobs | Container Instances |

## Security Considerations

- `ClusterProtectionLevel = EncryptAndSign` — all node-to-node communication is signed and encrypted.
- Cluster certificate in Key Vault with auto-renew policy (30 days before expiry).
- For production: use a CA-signed certificate (DigiCert or Let's Encrypt via Key Vault integration) instead of self-signed.

## Migration Consideration

Service Fabric is a mature but niche platform. For new greenfield projects in 2025, evaluate **Container Apps** or **AKS with Dapr** for stateful microservices — they have broader ecosystem support and simpler operations. Service Fabric remains the right choice for existing SF workloads and actor-model patterns with embedded state.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/service-fabric-stateful/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-fabric/cluster 0.5.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-fabric/cluster/0.5.3/avm/res/service-fabric/cluster). The module makes automatic upgrade wave zero and hierarchical zone upgrades explicit. Service Fabric retains three unused versions when application cleanup is enabled.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Terraform.** The original deploys Microsoft.ServiceFabric/clusters. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. Microsoft Fabric capacity is a separate Azure service.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.06 | $168.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
