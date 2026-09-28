# Azure Healthcare APIs (FHIR)

## Summary

Implements the [Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview) FHIR pattern — a Health Data Services workspace with FHIR R4 service and DICOM service, bulk-export storage, Key Vault Premium for PHI data encryption, and audit logs for HIPAA compliance.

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
| HDS Workspace | `hdws-<project>-<env>-<suffix>` | Container resource |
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
terraform init
terraform plan -var="project_name=myfhir" -var="environment=dev"
terraform apply -var="project_name=myfhir" -var="environment=dev"
```

## Security Considerations

- FHIR service uses AAD OAuth2 — no API keys
- All data tagged `DataClassification: PHI`
- FHIR AuditLogs enable HIPAA audit trail
- Key Vault Premium SKU for HSM-backed CMK readiness
- FHIR service MI has `Storage Blob Data Contributor` for bulk export

## Cost Considerations

- FHIR Service: ~$0.36/1,000 requests
- DICOM Service: ~$0.001/image stored
- Key Vault Premium: ~$1/10,000 operations

## Known Gaps

- MedTech service (IoMT) not configured
- SMART on FHIR proxy not configured
- Private endpoint for FHIR service not included
- CMK (customer-managed key) not wired to FHIR workspace
