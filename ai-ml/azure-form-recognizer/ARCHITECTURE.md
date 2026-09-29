# Architecture — Azure Document Intelligence

## Pattern
ML-powered document extraction for invoices, receipts, contracts, and custom forms.

## Key Design Decisions

1. **FormRecognizer kind** — maps to Document Intelligence service
2. **S0 SKU** — pay-per-use (1K pages free/month in dev)
3. **System identity** for Key Vault and Storage RBAC
4. **Prebuilt models**: invoice, receipt, W-2, ID document
5. **Custom models**: train on domain-specific layouts
