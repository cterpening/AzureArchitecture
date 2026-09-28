# Architecture — Pattern #107: Azure OpenAI Assistants API

## Design

This pattern provisions the full Azure OpenAI Assistants API stack: a language model for reasoning (GPT-4o), an embedding model for semantic search, and blob storage for file uploads and vector store persistence. All model calls flow through the custom subdomain endpoint.

## Component Diagram

```
  Client Applications
        │
        ▼ HTTPS
┌─────────────────────────────────────────────────────┐
│  Resource Group                                      │
│                                                      │
│  ┌──────────────────────────────────────────────┐   │
│  │  Azure OpenAI Account                        │   │
│  │  oai-<project>-<suffix>.openai.azure.com     │   │
│  │                                              │   │
│  │  ┌──────────────┐  ┌─────────────────────┐  │   │
│  │  │  gpt-4o      │  │text-embedding-3-    │  │   │
│  │  │  deployment  │  │large deployment     │  │   │
│  │  └──────────────┘  └─────────────────────┘  │   │
│  │  SystemAssigned MSI                          │   │
│  └──────────────┬───────────────────────────────┘   │
│                 │ Storage Blob Data Contributor      │
│  ┌──────────────▼───────────────┐                   │
│  │  Storage Account             │                   │
│  │  └── assistant-files (priv.) │                   │
│  └──────────────────────────────┘                   │
│                                                      │
│  ┌──────────────────────────────┐                   │
│  │  Log Analytics Workspace     │◄── Audit/Trace    │
│  └──────────────────────────────┘                   │
└─────────────────────────────────────────────────────┘
```

## Security Model

| Concern | Control |
|---|---|
| Endpoint access | Custom subdomain; restrict with network ACLs post-deploy |
| File access | MSI-based (no storage keys needed by OpenAI) |
| Audit | RequestResponse and Trace logs capture all API activity |
| Identity | System-assigned MSI, no stored credentials |

## Key Design Decisions

- **Custom subdomain**: Required for AAD token-based auth; enables VNET private endpoint DNS later.
- **text-embedding-3-large**: Superior embedding quality for RAG and semantic search scenarios.
- **Standard scale type**: Allows flexible token-based billing; switch to PTU for reserved throughput.
