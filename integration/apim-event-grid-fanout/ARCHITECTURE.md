# Architecture — Multi-region APIM + Event Grid Fanout

## Overview

This pattern combines Azure API Management as the API gateway with Azure Event Grid to deliver event-driven API fanout. When an API receives a request, APIM publishes an event to Event Grid, which simultaneously delivers it to all registered subscribers — enabling decoupled, scalable event routing across microservices.

## Architecture Diagram

```
                 Client Request
                       │
                       ▼
        ┌──────────────────────────────┐
        │  Azure API Management        │
        │  apim-apim-eg-fanout-dev     │
        │  Publisher policy sends      │
        │  events to Event Grid        │
        └──────────────┬───────────────┘
                       │ publishes event
                       ▼
        ┌──────────────────────────────┐
        │  Event Grid Topic            │
        │  egt-apim-eg-fanout-dev      │
        └─────────┬────────────────────┘
                  │ fanout
         ┌────────┴────────┐
         ▼                 ▼
  Handler 1          Handler 2
  (Function/         (Logic App/
   Service Bus)       Webhook)
```

## Fanout Pattern Benefits

- **Decoupling**: API publisher doesn't know about consumers
- **Scalability**: Add/remove subscribers without changing APIM
- **Reliability**: Event Grid retries failed deliveries (exponential backoff)
- **Filter**: Each subscriber can filter by event type or subject
