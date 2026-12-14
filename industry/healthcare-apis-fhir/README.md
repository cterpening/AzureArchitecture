# Azure Healthcare APIs (FHIR)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

## Summary

Deploys an Azure Health Data Services workspace, an R4 FHIR service, a DICOM service, bulk-export storage, a Premium Key Vault and FHIR audit logging. [Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview)

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/industries/healthcare/health-data-consortium>
- **Article Title**: Health data consortium on Azure

## Category

`industry`

## Status

✅ implemented

## Architecture Overview

- **Azure Health Data Services Workspace** — umbrella container for FHIR + DICOM + MedTech services
- **FHIR R4 Service** — managed FHIR server with AAD OAuth2 authentication; system-assigned MI for storage access
- **DICOM Service** — medical imaging DICOMweb-compliant endpoint
- **Storage Account** — `fhir-exports` container for bulk FHIR R4 export operations
- **Key Vault Premium** — CMK-ready for PHI data encryption; purge-protected
- **Log Analytics** — FHIR AuditLogs for HIPAA BAA audit trail

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| HDS Workspace | `hdws<project><env><suffix>` | Container resource |
| FHIR Service | `fhir-<project>-<env>-<suffix>` | R4, AAD auth |
| DICOM Service | `dicom-<project>-<suffix>` | DICOMweb |
| Storage Account | `stfhir<project><suffix>` | Bulk export |
| Key Vault | `kv-<project>-<suffix>` | Premium, PHI |
| Log Analytics | `log-<project>-<env>-<suffix>` | 90-day retention |

## Prerequisites

- `Microsoft.HealthcareApis` provider registered
- Azure AD app registration for FHIR audience

## Usage — Terraform

```bash
cd industry/healthcare-apis-fhir
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=myfhir" -var="environment=dev"
terraform -chdir=terraform apply -var="project_name=myfhir" -var="environment=dev"
```

## Security Considerations

- FHIR service uses AAD OAuth2 — no API keys
- All data tagged `DataClassification: PHI`
- FHIR AuditLogs capture access events for review
- Key Vault Premium SKU for HSM-backed CMK readiness
- FHIR service MI has `Storage Blob Data Contributor` for bulk export

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.06 | $168.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- FHIR Service: ~$0.36/1,000 requests
- DICOM Service: ~$0.001/image stored
- Key Vault Premium: ~$1/10,000 operations

## Known Gaps

- MedTech service (IoMT) not configured
- SMART on FHIR proxy not configured
- Private endpoint for FHIR service not included
- CMK (customer-managed key) not wired to FHIR workspace

## Endpoint, names and export verification

The FHIR endpoint uses both the workspace and service names. The Terraform output and authentication audience now agree. Update clients or app registrations that used the earlier address before changing a running service. The workspace requires lowercase alphanumeric characters, so the starter removes the three invalid separators. Other valid short names retain their existing spelling. Longer candidates receive a deterministic hash suffix. Review any replacement shown by an existing stack's plan. [Workspace naming rules](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-quickstart)

Both entry points configure the export account and grant the FHIR managed identity Storage Blob Data Contributor on that account. The caller also needs the FHIR Data Exporter application role. On an approved instance, retrieve the capability statement from the output URL's `/metadata` endpoint, then export synthetic data and verify the resulting blobs. [Microsoft export configuration](https://learn.microsoft.com/en-us/azure/healthcare-apis/fhir/configure-export-data)

The Terraform suite exercises a short existing name and an overlength configuration. Two Bicep snapshots check the endpoint, export account and role scope. Run `terraform -chdir=terraform test` after backend-disabled initialization and `python bicep/tests/validate.py --bicep bicep` from this starter.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/healthcare-apis-fhir/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/healthcare-apis/workspace 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/healthcare-apis/workspace/0.5.0/avm/res/healthcare-apis/workspace). The workspace retains its original public network access. Private endpoints and service-specific controls remain separately configured.

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.HealthcareApis/workspaces, Microsoft.HealthcareApis/workspaces/fhirservices.
