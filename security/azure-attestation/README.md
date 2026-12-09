# Azure Attestation

Pattern #204 — Azure Attestation Service for cryptographic verification of trusted execution environments.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_attestation_provider` | Attestation provider endpoint |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Attestation/attestationProviders.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Attestation/attestationProviders.
