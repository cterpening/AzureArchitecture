# Architecture Decision Record — Azure AI Document Intelligence

## Status
Implemented

## Context

Enterprises process millions of documents annually — invoices, contracts, receipts, ID documents, tax forms. Manual data entry is slow, error-prone, and expensive. Azure AI Document Intelligence provides REST and SDK APIs to extract structured data from these documents using pre-trained and custom models, eliminating manual extraction at scale.

## Architecture Decisions

### 1. FormRecognizer kind for `azurerm_cognitive_account`
The Terraform resource `azurerm_cognitive_account` with `kind = "FormRecognizer"` is the correct resource type for Azure AI Document Intelligence. The service was rebranded from "Form Recognizer" to "Azure AI Document Intelligence" in 2023, but the ARM resource kind remains `FormRecognizer`.

### 2. User-Assigned Managed Identity
A user-assigned identity is used instead of system-assigned to allow the identity to be pre-created and granted permissions before the Document Intelligence service is provisioned. This supports least-privilege RBAC without storing API keys in application code.

### 3. Storage Layout: documents/ and results/
- `documents/` — input container for PDF, TIFF, JPEG, PNG source files
- `results/` — output container for JSON analysis results

Applications write raw documents to `documents/`, trigger analysis via SDK, then read structured JSON from `results/`.

### 4. SKU Selection
- `F0` — free tier, limited to 500 pages/month, suitable for development only
- `S0` — standard tier, pay-per-page, suitable for production

### 5. Custom Subdomain Name
Required for `azurerm_cognitive_account` with network ACLs or managed identity. Set equal to the resource name for consistency.

## Deviations from Reference Architecture
- Private endpoints not included (add `azurerm_private_endpoint` for production VNet-integrated deployments)
- Custom model training pipeline not automated (requires labeled data and training API calls post-deployment)
