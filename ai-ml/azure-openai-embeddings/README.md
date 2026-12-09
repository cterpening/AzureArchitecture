# Azure OpenAI Embeddings

Pattern #218 — Azure OpenAI with text-embedding-3-large deployment for vector search and RAG.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_cognitive_account` (OpenAI) | OpenAI account (S0) |
| `azurerm_cognitive_deployment` | text-embedding-3-large (capacity 10k TPM) |
| `azurerm_storage_account` | Storage for embedding artifacts |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
