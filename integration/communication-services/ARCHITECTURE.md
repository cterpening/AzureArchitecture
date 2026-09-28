# Architecture Decision Record — Azure Communication Services

## Status
Accepted

## Context
Applications require programmable communication capabilities (SMS, email, voice, video) without managing telephony infrastructure. Azure Communication Services provides these capabilities as REST APIs.

## Decision
Deploy ACS with Azure-managed email domain for immediate email sending capability. Event Grid integration enables event-driven workflows (e.g., react to incoming SMS or call events).

## Key Design Decisions

### 1. Azure Managed Email Domain
Using `AzureManagedDomain` provides an immediately-available `@<guid>.azurecomm.net` sender. Custom domains require DNS verification — document as a post-deploy step for production.

### 2. Storage Account for Call Recording
A separate storage account with `SystemAssigned` managed identity avoids storing connection strings. Role assignments (`Storage Blob Data Contributor`) should be configured after deployment.

### 3. Event Grid System Topic
ACS raises events for: incoming messages, call started/ended, SMS delivery reports, email delivery status. Subscriptions can route to Logic Apps, Functions, or Event Hubs.

### 4. Global Resource Placement
ACS and email service resources are `global` — they are not region-bound. Only ancillary resources (storage, log analytics) are pinned to a specific region.

## Consequences
- **Positive**: No telephony infrastructure to manage, pay-per-use pricing
- **Positive**: Azure-managed domain enables email within minutes of deployment
- **Negative**: Custom domain DNS verification adds deployment complexity
- **Trade-off**: Azure-managed domain cannot be customized (BYOD requires DNS TXT records)

## References
- [Azure Communication Services overview](https://learn.microsoft.com/azure/communication-services/overview)
- [Email domains and sender authentication](https://learn.microsoft.com/azure/communication-services/concepts/email/email-domain-and-sender-authentication)
- [ACS Event Grid integration](https://learn.microsoft.com/azure/communication-services/concepts/event-grid)
