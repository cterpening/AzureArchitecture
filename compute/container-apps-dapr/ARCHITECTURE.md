# Architecture Decision Record — Azure Container Apps with Dapr

## Status
Accepted

## Context
Microservice architectures require service invocation, pub/sub messaging, state management, and secret management across loosely-coupled services. Dapr (Distributed Application Runtime) provides these building blocks as sidecar APIs, decoupling application code from infrastructure concerns.

## Decision
Deploy Container Apps environment with Dapr pub/sub using Azure Service Bus Topics as the message broker. Each service uses a user-assigned managed identity for credential-free broker access.

## Key Design Decisions

### 1. Dapr pub/sub Component
The `pubsub.azure.servicebus.topics` component connects Dapr's pub/sub API to Service Bus. The `azureClientId` metadata field selects the user-assigned managed identity for authentication — no connection strings in component metadata.

### 2. User-Assigned Managed Identity
A single shared user-assigned identity holds:
- `AcrPull` on the container registry
- `Azure Service Bus Data Owner` on the Service Bus namespace

This avoids admin credentials and key rotation.

### 3. Separate Publisher and Processor Apps
Two apps model a realistic order processing pipeline. The publisher posts messages to the `orders` topic; the processor subscribes and handles them. Scaling rules can be added independently (e.g., KEDA scaling for the processor based on Service Bus queue depth).

### 4. Placeholder Images
Both apps use `mcr.microsoft.com/azuredocs/containerapps-helloworld` as a placeholder. Replace with actual application images from the ACR after push.

## Consequences
- **Positive**: Dapr abstracts broker implementation — swap Service Bus for Event Hubs or Redis without code changes
- **Positive**: Managed identity authentication removes secrets from component config
- **Negative**: Dapr sidecar adds ~10ms overhead to service-to-service calls
- **Trade-off**: Standard SKU Service Bus sufficient for development; upgrade to Premium for VNet integration in production

## References
- [Container Apps with Dapr](https://learn.microsoft.com/azure/container-apps/dapr-overview)
- [Dapr pub/sub for Azure Service Bus](https://docs.dapr.io/reference/components-reference/supported-pubsub/setup-azure-servicebus-topics/)
- [Managed identity with Dapr](https://learn.microsoft.com/azure/container-apps/managed-identity)
