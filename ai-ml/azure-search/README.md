# Azure AI Search

Pattern #180 — Managed search-as-a-service (formerly Azure Cognitive Search) with semantic AI capabilities.

## Overview

Azure AI Search provides full-text search, faceting, filtering, and AI-powered semantic ranking for any indexed content. This pattern deploys a Standard tier service with system-assigned identity.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Search Service | `Microsoft.Search/searchServices` | Search engine |

## References

- [Azure AI Search overview](https://learn.microsoft.com/en-us/azure/search/search-what-is-azure-search)
