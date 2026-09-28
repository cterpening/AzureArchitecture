# Architecture: Azure Logic Apps Standard

## Design Decisions

### Standard vs Consumption
Standard SKU uses a dedicated App Service Plan (WS1/2/3), enabling VNet integration, multiple workflows per app, stateless + stateful modes, and local development. Consumption SKU is serverless but lacks VNet integration and local dev tooling.

### WS1 Plan
WS1 (1 vCore, 3.5 GB RAM) is the entry-level Standard plan suitable for dev/test and moderate workloads. Scale to WS2 or WS3 for production.

### VNet Integration
The Logic App connects to the VNet via subnet delegation (`Microsoft.Web/serverFarms`). This enables outbound calls to private resources (SQL, Service Bus, Storage with Private Endpoints) without traversing the public internet.

## Architecture Diagram

```
Internet / Event Source
   │  HTTPS trigger (if public endpoint enabled)
   ▼
Logic App Standard (logic-logicapp-dev)
   │  VNet Integration ────────────────────────────────────┐
   │                                                        │
   ├─ Stateful Workflow                                     │
   │   ├─ HTTP Trigger / Service Bus Trigger               │
   │   ├─ Condition / Switch actions                       │
   │   ├─ HTTP action → private API via VNet               │◄─ VNet
   │   └─ Send Email / Notify action                       │
   │                                                        │
   └─ Stateless Workflow (low latency, no history)         │
                                                            │
Storage Account (workflow state) ◄──────────────────────── │
App Insights (telemetry) ◄────────────────────────────────  │
Log Analytics ◄─────────────────────────────────────────── ┘
```

## Workflow Types

| Type | State Storage | History | Throughput | Use Case |
|---|---|---|---|---|
| Stateful | Azure Storage | Yes | Moderate | Long-running, reliable |
| Stateless | In-memory only | No | High | Short-lived, high-volume |

## Security Architecture

| Control | Implementation |
|---|---|
| Outbound network | VNet integration → private subnet |
| Identity | SystemAssigned (credential-less connectors) |
| HTTPS | Enforced (http only → redirect) |
| Secrets | Key Vault references via managed identity |
| CAF tagging | All 6 mandatory tags applied |
