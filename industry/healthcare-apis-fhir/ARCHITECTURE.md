# Architecture: Azure Healthcare APIs (FHIR)

## Overview

This pattern implements the [Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview) reference architecture for HIPAA/HITECH-aligned healthcare workloads. It provisions a Health Data Services workspace with a FHIR R4 service and DICOM service, PHI-encrypted storage for bulk export, Key Vault Premium with HSM-backed keys, and comprehensive audit logging.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     Azure Health Data Services                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              Health Data Services Workspace               │   │
│  │  ┌──────────────────┐   ┌──────────────────────────────┐ │   │
│  │  │   FHIR R4 Service │   │       DICOM Service          │ │   │
│  │  │  (HL7 FHIR R4)   │   │   (WADO-RS / STOW-RS)        │ │   │
│  │  └────────┬─────────┘   └──────────────┬───────────────┘ │   │
│  └───────────┼──────────────────────────── ┼────────────────┘   │
│              │                             │                     │
│   ┌──────────▼─────────┐   ┌──────────────▼───────────────┐    │
│   │  Bulk Export Storage│   │  Azure Monitor / Diagnostics  │    │
│   │  (ADLS Gen2, CMK)  │   │  Log Analytics Workspace      │    │
│   └────────────────────┘   └──────────────────────────────┘    │
│                                                                  │
│   ┌──────────────────────┐  ┌──────────────────────────────┐   │
│   │   Key Vault Premium   │  │   User-Assigned Managed ID   │   │
│   │  (HSM-backed CMK)    │  │  (FHIR + Storage access)     │   │
│   └──────────────────────┘  └──────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

## Components

| Resource | SKU / Tier | Purpose |
|---|---|---|
| Health Data Services Workspace | Standard | Container for FHIR + DICOM services |
| FHIR R4 Service | Standard | HL7 FHIR R4 REST API endpoint |
| DICOM Service | Standard | Medical imaging (WADO-RS / STOW-RS) |
| Storage Account (ADLS Gen2) | Standard LRS | Bulk export destination for FHIR |
| Key Vault | Premium (HSM) | CMK for PHI data encryption |
| User-Assigned Managed Identity | — | Workload identity for service access |
| Log Analytics Workspace | PerGB2018 | Centralised audit and diagnostic logs |
| Diagnostic Settings | — | Audit logs for FHIR and DICOM services |

## Data Flow

1. **FHIR Ingestion** — Clients submit HL7 FHIR R4 bundles via HTTPS to the FHIR service endpoint. Azure AD (Entra ID) tokens are required.
2. **DICOM Upload** — Medical imaging devices push DICOM files via STOW-RS; DICOMweb clients retrieve via WADO-RS.
3. **Bulk Export** — FHIR `$export` operation writes NDJSON files to the ADLS Gen2 storage account, encrypted with the HSM-backed CMK.
4. **Audit Logging** — All API access events stream to Log Analytics for HIPAA audit trail requirements.
5. **Key Management** — Key Vault Premium stores the Customer-Managed Key; the User-Assigned Managed Identity has `Key Vault Crypto User` role.

## Security Controls

| Control | Implementation |
|---|---|
| Authentication | Azure AD (Entra ID) OAuth 2.0 tokens required for all API calls |
| Encryption at rest | Customer-Managed Key (CMK) via Key Vault Premium (HSM-backed) |
| Encryption in transit | TLS 1.2+ enforced on all endpoints |
| Data classification | `Confidential` tag applied to all resources |
| Audit logging | FHIR AuditLogs + AllMetrics → Log Analytics |
| Identity | User-Assigned Managed Identity (no shared secrets) |
| Key rotation | Key Vault supports automatic key rotation policies |

## Compliance Notes

- **HIPAA / HITECH**: FHIR service supports PHI workloads under Microsoft's HIPAA BAA. Audit logs, CMK, and access controls meet HIPAA Security Rule requirements.
- **DICOM compliance**: DICOM service follows DICOMweb standards (WADO-RS, STOW-RS, QIDO-RS).
- **Data residency**: All resources are deployed to a single Azure region (configurable via `location` variable).

## CAF Tagging

All resources carry the six mandatory CAF tags:

| Tag | Default Value |
|---|---|
| `Environment` | `dev` |
| `Workload` | `healthcare-fhir` |
| `ManagedBy` | `Terraform` |
| `Owner` | `platform-team` |
| `CostCenter` | `CC-HEALTHCARE` |
| `DataClassification` | `Confidential` |

## Deployment Notes

- **Quota**: Health Data Services Workspace requires the `Microsoft.HealthcareApis` resource provider to be registered in the subscription.
- **Key Vault**: Key Vault Premium (HSM tier) incurs additional cost vs. Standard. The `purge_protection_enabled = true` setting prevents accidental key deletion.
- **Soft delete**: Storage account uses 7-day soft delete for blob protection.
- **Bicep**: Uses `Microsoft.HealthcareApis/workspaces` and `Microsoft.HealthcareApis/workspaces/fhirservices` resource types. BCP081 warnings on these types are non-blocking (type library not yet published for newer API versions).

## References

- [Azure Health Data Services overview](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-overview)
- [FHIR service in Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/fhir/overview)
- [DICOM service overview](https://learn.microsoft.com/en-us/azure/healthcare-apis/dicom/dicom-services-overview)
- [HIPAA compliance on Azure](https://learn.microsoft.com/en-us/azure/compliance/offerings/offering-hipaa-us)
- [Customer-managed keys for Azure Health Data Services](https://learn.microsoft.com/en-us/azure/healthcare-apis/healthcare-apis-configure-customer-managed-key)
