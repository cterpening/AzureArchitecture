# Architecture — Azure SignalR Service Real-Time Web

## Design Decisions

- **Azure SignalR Service in Default Mode**: Decouples client WebSocket connections from web application instances. The web app manages business logic and sends messages to SignalR, which handles thousands of persistent client connections efficiently without exhausting backend server resources.
- **Node.js 18 LTS on App Service Linux B1**: Provides a reliable, cost-effective hosting runtime for Express/NestJS with the `@microsoft/signalr` server SDK.
- **Workspace-Based Application Insights**: Consolidates application telemetry, dependency tracing, and SignalR diagnostic logs into a single Log Analytics workspace for unified querying via KQL.
- **Managed Identity Enabled**: System-Assigned Managed Identity is provisioned on the Web App and SignalR service to establish a baseline for identity-based access control.

## Real-Time Architecture Diagram

```
[ Browser / Mobile Clients ]
        │
        │ 1. Negotiate / Auth (/hub/negotiate)
        ▼
[ Azure Linux Web App (Node.js 18 LTS) ]
  │  (Runs SignalR Hub & Server SDK)
  │
  │ 2. Return SignalR Service Endpoint & Client Access Token
  ▼
[ Browser / Mobile Clients ]
        │
        │ 3. Persistent WebSocket / SSE Connection
        ▼
[ Azure SignalR Service (Standard S1) ] ◄════ (5 Persistent Server Connections) ════► [ Azure Linux Web App ]
        │                                                                                     │
        │ Diagnostics (AllLogs, AllMetrics)                                                   │ Telemetry & Traces
        ▼                                                                                     ▼
[ Log Analytics Workspace ] ◄──────────────────────────────────────────────────── [ Application Insights ]
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
