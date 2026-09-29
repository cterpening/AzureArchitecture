# Azure API Management Developer Portal

Pattern #191 — API Management with self-hosted developer portal for API discovery and testing.

## Overview

Azure API Management provides a managed API gateway, developer portal, and analytics. The developer portal allows API consumers to discover, test, and subscribe to APIs. This pattern deploys Developer SKU (single unit).

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| APIM Instance | `Microsoft.ApiManagement/service` | API gateway + portal |

## References

- [Azure API Management overview](https://learn.microsoft.com/en-us/azure/api-management/api-management-key-concepts)
- [Developer portal](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-developer-portal)
