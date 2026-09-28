# Azure AI Document Intelligence

> **Source**: [Azure Architecture Center — AI Document Intelligence](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/build-deploy-custom-models)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys **Azure AI Document Intelligence** (formerly Form Recognizer) — a cloud-based AI service that extracts text, key-value pairs, tables, and structured data from documents (invoices, contracts, receipts, forms). This pattern provisions the Document Intelligence service, a Storage Account for source documents and results, a Key Vault, and a User-Assigned Managed Identity for secretless access.

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│ Resource Group                                             │
│                                                            │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  Azure AI Document Intelligence (FormRecognizer S0)  │  │
│  │  • Prebuilt models: invoice, receipt, ID, W2, ...    │  │
│  │  • Custom models: train on your own documents        │  │
│  │  • Layout model: general document structure          │  │
│  │  • UserAssigned managed identity                     │  │
│  └───────────────┬──────────────────────────────────────┘  │
│                  │ reads via Storage Blob Data Contributor  │
│  ┌───────────────▼──────────────────────────────────────┐  │
│  │  Storage Account (LRS)                               │  │
│  │  • documents/  — source files (PDF, TIFF, JPEG, PNG) │  │
│  │  • results/    — JSON analysis output                │  │
│  └──────────────────────────────────────────────────────┘  │
│                                                            │
│  ┌───────────────────────┐  ┌─────────────────────────┐   │
│  │  Key Vault (RBAC)     │  │  Log Analytics          │   │
│  │  API keys + secrets   │  │  Audit + metrics logs   │   │
│  └───────────────────────┘  └─────────────────────────┘   │
│                                                            │
│  User-Assigned Managed Identity (no secrets in code)       │
└────────────────────────────────────────────────────────────┘
```

## Document Models Available

| Model | Use Case | API |
|-------|---------|-----|
| `prebuilt-invoice` | Extract vendor, line items, totals | REST / SDK |
| `prebuilt-receipt` | Retail receipts | REST / SDK |
| `prebuilt-idDocument` | Passports, driver's licenses | REST / SDK |
| `prebuilt-w2` | W2 tax forms | REST / SDK |
| `prebuilt-layout` | General document structure + tables | REST / SDK |
| Custom model | Train on your labeled data | REST / SDK |

## CAF Compliance

| Check | Status |
|-------|--------|
| CAF naming (`docintel-`, `st`, `kv-`, `log-`, `id-`) | ✅ |
| 6 mandatory tags | ✅ |
| User-assigned managed identity (no API keys in app code) | ✅ |
| RBAC on Key Vault | ✅ |
| TLS 1.2 on storage | ✅ |
| Diagnostic settings → Log Analytics | ✅ |

## Deployment — Terraform

```bash
cd ai-ml/ai-document-intelligence
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

```bash
az group create --name rg-docintel-dev --location eastus
az deployment group create \
  --resource-group rg-docintel-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

## Variables

| Name | Default | Description |
|------|---------|-------------|
| `project_name` | — | Lowercase alphanumeric, max 12 chars |
| `environment` | `dev` | `dev` \| `staging` \| `prod` |
| `location` | `eastus` | Azure region |
| `docintel_sku` | `S0` | `F0` (free, dev) or `S0` (standard) |
| `log_retention_days` | `30` | Log Analytics retention |

## Analyzing a Document (Python SDK)

```python
from azure.ai.formrecognizer import DocumentAnalysisClient
from azure.identity import DefaultAzureCredential

endpoint = "<your-endpoint>"
client = DocumentAnalysisClient(endpoint, DefaultAzureCredential())

with open("invoice.pdf", "rb") as f:
    poller = client.begin_analyze_document("prebuilt-invoice", f)
result = poller.result()

for invoice in result.documents:
    print(f"Vendor: {invoice.fields.get('VendorName').value}")
    print(f"Total: {invoice.fields.get('InvoiceTotal').value}")
```

## References

- [Azure AI Document Intelligence documentation](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/)
- [Prebuilt models overview](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/concept-model-overview)
- [Python SDK quickstart](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/quickstarts/get-started-sdks-rest-api?view=doc-intel-4.0.0)

---
*Made with IBM Bob — Azure Architecture Accelerator*
