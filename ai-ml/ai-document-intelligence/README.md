# Azure AI Document Intelligence

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — AI Document Intelligence](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/build-deploy-custom-models)
> **Category**: AI & Machine Learning
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

For text inside detected objects, use the [AI Builder, Document Intelligence and Azure Function workflow](sharepoint-ocr/OBJECTS.md). A [whole-page OCR configuration](sharepoint-ocr/README.md) is also available.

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
│                  │ optional training read via system ID     │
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

## Custom model training and promotion

Train a two-field transfer form, evaluate it on held-out documents, then run a timer Function against an explicitly promoted model ID. The release package includes synthetic forms, service-compatible label generation, Azure SDK calls and repeatable tests. [Build and publish a custom extraction model](CUSTOM_MODELS.md)

## Document Models Available

| Model | Use Case | API |
|-------|---------|-----|
| `prebuilt-invoice` | Extract vendor, line items, totals | REST / SDK |
| `prebuilt-receipt` | Retail receipts | REST / SDK |
| `prebuilt-idDocument` | Passports, driver's licenses | REST / SDK |
| `prebuilt-tax.us.w2` | W2 tax forms | REST / SDK |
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
cd ai-ml/ai-document-intelligence/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## Deployment — Bicep

Run this example from the starter folder containing this README.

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
| `location` | `eastus2` in Terraform | Bicep uses the resource group location. The example parameter files choose East US. |
| `docintel_sku` | `S0` | `F0` (free, dev) or `S0` (standard) |
| `log_retention_days` | `30` | Log Analytics retention |

## Analyzing a Document (Python SDK)

```python
from azure.ai.documentintelligence import DocumentIntelligenceClient
from azure.identity import DefaultAzureCredential

endpoint = "<your-endpoint>"
with DefaultAzureCredential() as auth, DocumentIntelligenceClient(endpoint, auth) as client:
    with open("invoice.pdf", "rb") as source:
        result = client.begin_analyze_document("prebuilt-invoice", source, content_type="application/pdf").result()
    for invoice in result.documents or []:
        for name in ("VendorName", "InvoiceTotal"):
            field = (invoice.fields or {}).get(name)
            if field:
                print(name, field.content)

```

## References

- [Azure AI Document Intelligence documentation](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/)
- [Prebuilt models overview](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/concept-model-overview)
- [Python SDK quickstart](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/quickstarts/get-started-sdks-rest-api?view=doc-intel-4.0.0)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/ai-document-intelligence/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.06 | $168.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
