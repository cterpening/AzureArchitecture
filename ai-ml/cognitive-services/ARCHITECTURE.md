# Architecture: Azure Cognitive Services Multi-Service

## Design Decisions

### Multi-Service vs Single-Service
The `CognitiveServices` kind creates a multi-service account — one endpoint and one key grants access to all AI services. Single-service accounts (e.g., `ComputerVision`, `TextAnalytics`) are isolated per service and have independent quotas. Use multi-service for flexibility during development; consider single-service for production quota isolation.

### Custom Subdomain
Required for Azure AD authentication. The custom subdomain name forms the endpoint: `https://{name}.cognitiveservices.azure.com`. Must be globally unique.

## Security Architecture

| Control | Implementation |
|---|---|
| Auth | Subscription key or Azure AD Bearer token |
| Identity | SystemAssigned for server-side calls |
| Network | Public (restrict with Private Endpoint in prod) |
| Audit | Request/Response logs to Log Analytics |
| CAF tagging | All 6 mandatory tags applied |

## Authentication Pattern

```python
# Using managed identity (recommended for production)
from azure.identity import ManagedIdentityCredential
from azure.ai.textanalytics import TextAnalyticsClient

credential = ManagedIdentityCredential()
client = TextAnalyticsClient(
    endpoint="https://cog-cogsvcs-dev.cognitiveservices.azure.com/",
    credential=credential
)
```
