# Azure Attestation

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #204 — Azure Attestation Service for cryptographic verification of trusted execution environments.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_attestation_provider` | Attestation provider endpoint |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Attestation/attestationProviders.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Attestation/attestationProviders.
