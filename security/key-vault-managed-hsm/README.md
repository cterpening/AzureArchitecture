# Azure Key Vault + Managed HSM

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Summary

Enterprise secret and key management using Azure Key Vault with RBAC authorization and optional Managed HSM for FIPS 140-2 Level 3 hardware-backed key operations. Includes user-assigned identity for app access, deployer admin role assignment, audit logging, and 90-day soft-delete protection.

## Source

[Azure Key Vault overview](https://learn.microsoft.com/en-us/azure/key-vault/general/overview)

## Category

`security`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Key Vault** (Standard, RBAC) — secrets, keys, and certificates with 90-day soft-delete
- **User-Assigned Identity** — app identity with `Key Vault Secrets User` role
- **Managed HSM** (optional) — Standard_B1 SKU for FIPS 140-2 Level 3 hardware keys
- **Log Analytics** — AuditEvent and policy evaluation logs

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_key_vault` | Secret and key management |
| `azurerm_user_assigned_identity` | App identity for KV access |
| `azurerm_role_assignment` (app) | Key Vault Secrets User |
| `azurerm_role_assignment` (deployer) | Key Vault Administrator |
| `azurerm_key_vault_managed_hardware_security_module` | Optional HSM (FIPS 140-2 L3) |
| `azurerm_log_analytics_workspace` | Audit log sink |

## Prerequisites

- Azure subscription
- Terraform >= 1.3.0, AzureRM 5.16.0
- For Managed HSM: quota approval required in target region

## Usage

```bash
cd security/key-vault-managed-hsm
terraform -chdir=terraform init
terraform -chdir=terraform apply -var="project_name=myproj" -var="environment=prod"
```

With Managed HSM:

```bash
terraform -chdir=terraform apply -var="project_name=myproj" -var="deploy_managed_hsm=true"
```

## Accessing Key Vault from Applications

Applications use the managed identity client ID with `DefaultAzureCredential`:

```python
from azure.identity import ManagedIdentityCredential
from azure.keyvault.secrets import SecretClient

credential = ManagedIdentityCredential(client_id="<app_identity_client_id>")
client = SecretClient(vault_url="<key_vault_uri>", credential=credential)
secret = client.get_secret("my-secret")
```

## Customization

- Add additional RBAC assignments for specific teams/services
- Enable private endpoint for network-restricted access
- Add Key Vault Firewall for IP/VNet restrictions

## Operational Considerations

- Soft-delete: 90 days — accidentally deleted secrets recoverable for 90 days
- Purge protection: enabled — prevents permanent deletion during retention window
- RBAC mode: uses Azure RBAC (not access policies) for fine-grained control

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.45 | $13.83 | $165.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Key Vault Standard: ~$0.03/10,000 operations
- Managed HSM Standard_B1: ~$1.60/hour (only deploy when required)

## Security Considerations

- DataClassification: Confidential — stores encryption keys and secrets
- Purge protection prevents destruction of keys even by admins
- Audit logs stream to Log Analytics — 90-day retention
- Use private endpoints to prevent internet exposure in production

## Known Gaps

- Private endpoint not included in this baseline
- Key rotation policy not configured — add `azurerm_key_vault_key` with rotation policy

## Next Steps

- Add Key Vault Private Endpoint with private DNS zone
- Configure key rotation policies for cryptographic keys
- Integrate with Azure Backup for Key Vault backup

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-keyvault-managedhsm 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-keyvault-managedhsm/azure/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.KeyVault/managedHSMs.
