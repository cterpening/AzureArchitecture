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

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
