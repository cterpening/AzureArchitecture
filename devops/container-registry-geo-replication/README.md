# Azure Container Registry with Geo-Replication

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Enterprise-grade container image registry using **Azure Container Registry Premium** with multi-region geo-replication, customer-managed key (CMK) encryption, zone redundancy, and managed-identity-based pull access. Geo-replication pushes image layers to all configured replicas so that AKS clusters in any region pull from a local endpoint — improving pull latency and eliminating cross-region egress charges.

## Source Reference

- [Azure Container Registry geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication)
- [Container Registry Premium features](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-skus)

## Category

`devops`

## Status

✅ Implemented

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│  Azure Container Registry Premium                            │
│  (Primary: East US)                                          │
│  • Zone redundancy                                           │
│  • CMK encryption (Key Vault Premium)                        │
│  • Admin disabled — RBAC only                                │
│  • Untagged-manifest retention                               │
└──────────────────────┬──────────────────────────────────────┘
                       │ auto-replication
          ┌────────────┴──────────────┐
          ▼                           ▼
┌──────────────────┐       ┌──────────────────┐
│  Replica         │       │  Replica         │
│  West US 2       │       │  West Europe     │
│  (zone-redundant)│       │  (zone-redundant)│
│  regional EP     │       │  regional EP     │
└──────────────────┘       └──────────────────┘
          ▲                           ▲
    AKS (West US)            AKS (Europe)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Registry audit and metrics |
| `azurerm_user_assigned_identity` | MSI for registry → Key Vault CMK access |
| `azurerm_key_vault` (Premium) | HSM-backed CMK storage |
| `azurerm_key_vault_key` | RSA-2048 CMK for registry encryption |
| `azurerm_container_registry` (Premium) | Registry with geo-replication, zone redundancy |
| `azurerm_role_assignment` (×2) | Key Vault Crypto Officer (deployer), Crypto Service Encryption User (registry MSI) |
| `azurerm_monitor_diagnostic_setting` | Repository events + login events → Log Analytics |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- Premium SKU required for geo-replication (`Standard` and `Basic` do not support it)

## Usage

### Terraform

```hcl
# terraform.tfvars
project_name          = "myregistry"
environment           = "prod"
primary_location      = "eastus"
replication_locations = ["westus2", "westeurope"]
```

```bash
cd devops/container-registry-geo-replication/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myregistry-prod --location eastus
az deployment group create \
  --resource-group rg-myregistry-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myregistry environment=prod \
               replicationLocations='["westus2","westeurope"]'
```

### Push an image

```bash
# Login (uses your Azure AD credentials — no admin password needed)
az acr login --name <registry-name>

# Tag and push
docker tag myapp:latest <registry-name>.azurecr.io/myapp:latest
docker push <registry-name>.azurecr.io/myapp:latest
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `primary_location` | `eastus` | Primary registry region |
| `replication_locations` | `["westus2","westeurope"]` | Additional replica regions |
| `public_network_access_enabled` | `true` | Set `false` for private-only access |
| `log_retention_days` | `30` | Log Analytics retention days |

## Operational Considerations

- **Replication lag**: Image pushes replicate asynchronously. Regional replicas typically reach consistency within seconds for small layers and minutes for large base images.
- **Regional endpoints**: `regional_endpoint_enabled = true` gives each replica a unique hostname (e.g., `acr.westus2.azurecr.io`) — AKS image pull config should target the nearest endpoint.
- **CMK rotation**: Rotating the Key Vault key version requires updating the `encryption.keyVaultProperties.keyIdentifier` reference in the registry. Use key auto-rotation policy in Key Vault and set the registry to use the key _without_ version pinning for zero-downtime rotation.
- The Bicep deployment purges untagged manifests after seven days. Azure supports registry soft delete only for single-region registries with untagged-manifest retention disabled. [ACR soft-delete limitations](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-soft-delete-policy)
- Bicep grants the registry identity the Key Vault Crypto Service Encryption User role on the registry key. Registry creation waits for this assignment so the identity can wrap and unwrap the data encryption key.
- **Quarantine / continuous vulnerability scanning**: Enable Microsoft Defender for Containers to scan images on push.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, westeurope, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.00 | $152.08 | $1,824.93 |
| Including example usage | $5.38 | $163.61 | $1,963.29 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Premium SKU: ~$0.667/day base + per-replica storage and operations.
- Each replica is billed at the same rate as the primary (~$0.667/day).
- Zone redundancy within each region is included in the Premium SKU.
- Egress between the registry and AKS in the _same_ region is free.

## Security Considerations

- Admin user is disabled; authentication uses Azure RBAC (`AcrPull`, `AcrPush` roles).
- Customer-managed key via Key Vault Premium (HSM-backed) satisfies FIPS 140-2 Level 3.
- Public network access can be set to `false` and a Private Endpoint added for fully private connectivity.
- Diagnostic logs capture all repository events and login attempts for audit trails.

## Known Limitations

- CMK encryption is a one-time setting at creation; it cannot be removed after enabling.
- `zone_redundancy_enabled` on replicas requires the target region to support Availability Zones.
- Key Vault key creation requires `Key Vault Crypto Officer` role on the deployer principal.

## Next Steps

1. Assign `AcrPull` role to AKS kubelet identities in each region.
2. Configure private endpoints and disable public access for production environments.
3. Enable image signing (Notation + Ratify) for supply-chain integrity.
4. Set up a CI/CD pipeline (GitHub Actions / Azure DevOps) to push images on merge.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-containerregistry-registry 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerregistry-registry/azurerm/0.9.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/container-registry-geo-replication/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-registry/registry 0.13.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-registry/registry/0.13.3/avm/res/container-registry/registry). Bicep grants the registry identity key-scoped crypto service access before registration and preserves its versioned CMK. Both Bicep entry points disable incompatible registry soft delete while retaining seven-day untagged-manifest retention. The custom scenario disables public registry access, selects one replica and varies log retention.
