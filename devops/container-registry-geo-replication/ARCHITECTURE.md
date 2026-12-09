# Architecture Notes: Container Registry with Geo-Replication

## Design Decisions

### Premium SKU Requirement

Geo-replication, zone redundancy, customer-managed keys, and regional endpoints are all Premium-only features. This pattern targets production container supply chains where resilience and data-sovereignty controls are required.

### Identity and CMK Encryption

Registry encryption uses a **User-Assigned Managed Identity** rather than System-Assigned. This allows the identity to be pre-created, granted Key Vault access, and referenced in the registry's `encryption` block before the registry exists — which is the Terraform-safe ordering.

```
User-Assigned Identity
  └── Key Vault Crypto Service Encryption User → Key Vault Premium
         └── CMK Key (RSA-2048) ← registry uses for envelope encryption
```

A deployer role assignment (`Key Vault Crypto Officer`) is also created so that `azurerm_key_vault_key` can be provisioned during `terraform -chdir=terraform apply` without requiring a separate manual step.

### Geo-Replication

Replica count is parameterised via `replication_locations` (list of region strings). The Terraform `dynamic "georeplications"` block and Bicep `for` loop iterate over the list — add or remove regions without modifying the core resource definition.

Each replica has:
- `zone_redundancy_enabled = true` (survives single AZ failure in the replica region)
- `regional_endpoint_enabled = true` (unique hostname per region for AKS pull config)

### Registry policies in Bicep

| Policy | Setting | Purpose |
|---|---|---|
| Retention policy | 7 days | Auto-purge untagged manifests after 7 days |
| Soft delete | Disabled | Geo-replication and untagged-manifest retention require this setting |
| Export policy | Enabled | Allow image export (disable for air-gapped registries) |

### Network Access

`public_network_access_enabled` defaults to `true` for development simplicity. Production deployments should:
1. Set `public_network_access_enabled = false`
2. Add `azurerm_container_registry_network_rule_set` with IP allowlist OR
3. Add `azurerm_private_endpoint` pointing to the registry

## Pull Architecture for Multi-Region AKS

```
AKS cluster (East US)
  → imagePullPolicy
  → <acr>.azurecr.io      (resolves to East US primary)
  → pulls from local replica storage — no cross-region egress

AKS cluster (West Europe)
  → imagePullPolicy
  → <acr>.westeurope.azurecr.io  (regional endpoint)
  → pulls from West Europe replica — no cross-region egress
```

AKS `imagePullSecrets` should reference the regional endpoint hostname when using token-based auth. For MSI-based pull (`AcrPull` role on kubelet), the SDK auto-resolves the nearest replica.

## Key Vault Key Rotation

Recommended rotation approach:
1. Set Key Vault key rotation policy (e.g., rotate every 90 days)
2. Reference the key **without** version in the `keyIdentifier` (omit version component)
3. Registry re-wraps the data encryption key automatically on next use

Manual rotation: update `key_vault_key_id` in the Terraform resource to the new key version URI and run `terraform -chdir=terraform apply`.

## Security Hardening Checklist

- [ ] Disable admin user (already done in this pattern)
- [ ] Set `public_network_access_enabled = false` and add Private Endpoint
- [ ] Enable Microsoft Defender for Containers (scan on push)
- [ ] Enable image signing with Notation + Ratify admission webhook
- [ ] Configure OPA/Gatekeeper to deny unsigned or unscanned images
- [ ] Rotate CMK on a 90-day schedule via Key Vault rotation policy
- [ ] Restrict `AcrPush` to CI/CD service principals only; use `AcrPull` for AKS

## Cost Model

| Component | Cost driver |
|---|---|
| Premium registry (primary) | ~$0.667/day |
| Each geo-replica | ~$0.667/day |
| Storage | $0.003/GB/day (shared across regions) |
| Operations | Per 10k reads/writes |
| Egress (pull from same region) | **Free** |

For 3 regions (1 primary + 2 replicas): ~$2/day base cost.

## References

- [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication)
- [ACR Premium features](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-skus)
- [ACR customer-managed keys](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-customer-managed-keys)
- [ACR private endpoint](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-private-link)
- [Notation image signing](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-tutorial-sign-build-push)
