# Architecture: Azure Web PubSub

## Design Decisions

### WebSocket-as-a-Service vs Self-Hosted
Web PubSub eliminates the need to run a SignalR/Socket.IO server. Azure manages connection scalability, failover, and message routing. The application only handles business logic in the event handler.

### Hub Model
A hub is a logical grouping of connections. Clients connect to a named hub and can be grouped within it. This pattern creates a `default` hub suitable for single-application deployments; multi-tenant apps should use separate named hubs.

### Anonymous Connection Policy
Anonymous connections are denied — clients must present a JWT access token issued by the application server. This prevents unauthorized WebSocket connections.

### Event Handler vs Event Listener
- **Event Handler**: Server receives events and can respond (two-way). Required for `connect` (authentication) events.
- **Event Listener**: Server receives events, cannot respond (fire-and-forget). Used for audit/logging.

## Message Flow

```
Browser / Mobile App
   │  WebSocket upgrade (JWT in header)
   │
   ▼
Azure Web PubSub (wps-webpubsub-dev)
   │  Hub: default
   │  Group: myGroup
   │
   ├─ connect event ──────────────────────────► Event Handler
   │                                            (Azure Function / App Service)
   │                                            validates JWT, returns 200 or 401
   │
   ├─ user message event ────────────────────► Event Handler
   │                                            processes message, may broadcast
   │
   └─ disconnected event ────────────────────► Event Handler
                                                cleanup
```

## Client Access Token Flow

```
Client App
   │  POST /api/negotiate  (to your App Service)
   ▼
App Service / Azure Function
   │  generates ClientAccessToken with claims + TTL
   │  using Web PubSub SDK + connection string / managed identity
   ▼
Client App receives JWT + WebSocket URL
   │  WebSocket connect to wss://wps-webpubsub-dev.webpubsub.azure.com/client/hubs/default
   │  Authorization: Bearer <JWT>
   ▼
Azure Web PubSub validates JWT → connect event → Event Handler
```

## Security Architecture

| Control | Implementation |
|---|---|
| Client auth | JWT access token (anonymous connections denied) |
| Server-to-service | System-assigned identity + RBAC |
| Network isolation | Private Endpoint (Standard SKU, post-deploy) |
| Encryption | TLS 1.2+ on all connections |
| CAF tagging | All 6 mandatory tags applied |

## Scalability

- Scale units (Standard SKU): each unit = 1,000 concurrent connections
- Message throughput: 2 MB/s inbound, 2 MB/s outbound per unit
- Groups: unlimited; members per group: 1,000 per unit
- Auto-scale not supported — pre-provision based on expected peak
