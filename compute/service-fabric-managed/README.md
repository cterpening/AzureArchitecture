# Azure Service Fabric Managed Cluster

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary
Azure Service Fabric Managed Cluster (Basic SKU) with a single primary node type (3× Standard_D2s_v3). Managed cluster simplifies the Service Fabric experience by managing the underlying VMs, network, and storage.

## Source
[Service Fabric managed clusters overview](https://learn.microsoft.com/en-us/azure/service-fabric/overview-managed-cluster)

## Category
compute

## Status
✅ implemented

## Architecture Overview
A Service Fabric Managed Cluster is provisioned with a primary node type. The Basic SKU requires a single node type with 3 or more nodes. A load balancer rule exposes port 443. Node VMs run Windows Server 2022 Datacenter.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_service_fabric_managed_cluster` | Managed cluster (Basic SKU) |
| Primary node type | 3× Standard_D2s_v3, 128 GB data disk |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Change `admin_password` to a strong value before deployment

## Usage
```bash
cd compute/service-fabric-managed/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Upgrade to Standard SKU for multiple node types and zone redundancy
- Add additional node types for stateless services
- Configure custom certificates for cluster security

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.ServiceFabric/managedClusters.

**Terraform.** The original deploys Microsoft.ServiceFabric/managedClusters. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload. Microsoft Fabric capacity is a separate Azure service.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.84 | $451.28 | $5,415.41 |
| Including example usage | $15.29 | $465.08 | $5,581.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
