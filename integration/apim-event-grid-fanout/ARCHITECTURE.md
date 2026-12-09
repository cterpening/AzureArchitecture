# API Management and Event Grid fanout

The starter creates a single-region Developer API Management gateway and an Event Grid custom topic. Both get a system-assigned managed identity. The topic delivers an Event Grid schema event to each configured webhook subscription. Each subscription uses a stable handler slot and independently validates its HTTPS destination.

| Component | Responsibility |
|---|---|
| API Management | Provides the gateway. The application owner supplies APIs, operations and publishing policies. |
| Publisher | Authenticates to the custom topic and sends a valid event. This can be APIM configured by its owner or another authorized application. |
| Event Grid topic | Accepts events and delivers them to each subscribed handler using Event Grid's delivery and retry behavior. |
| Optional webhook handlers | Implement endpoint validation and process delivered events. Either slot can be provisioned independently. |

To make the gateway a publisher, grant its identity the necessary topic permission and configure the API operation to send events. A gateway with its own system-assigned identity alone does not publish requests. [Setup, migration and local tests](README.md) · [Microsoft Event Grid delivery and retry](https://learn.microsoft.com/en-us/azure/event-grid/delivery-and-retry)
