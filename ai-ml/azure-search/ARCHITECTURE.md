# Architecture — Azure AI Search

## Pattern
Full-text + AI-powered semantic search for enterprise content.

## Components

```
Data Sources ──▶ Indexers ──▶ Search Index
                                  │
                    REST/SDK ◄────┘
                                  │ Semantic ranking
                             Azure OpenAI
```

## Key Design Decisions

1. **Standard SKU** — semantic ranking, 50 indexes, 50 GB storage per partition
2. **System-assigned identity** for Azure RBAC on data sources
3. **Semantic search** — uses language models for relevance ranking
4. **Skillsets** — built-in AI enrichment (OCR, key phrases, entity)
