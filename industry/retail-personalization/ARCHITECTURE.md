# Architecture — Pattern #98: Retail Personalization Engine

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  ┌──────────────────────────┐   ┌──────────────────────────────┐   │
│  │  Azure OpenAI             │   │  Azure AI Search              │   │
│  │  oai-<project>-<suffix>   │   │  srch-<project>-<suffix>      │   │
│  │  Kind: OpenAI | S0        │   │  Standard | 1R x 1P           │   │
│  │  Identity: SystemAssigned │   │  Identity: SystemAssigned     │   │
│  │                           │   │                               │   │
│  │  ┌─────────────────────┐  │   │  Vector Index                 │   │
│  │  │  Deployment: gpt-4o  │  │   │  Semantic Ranker             │   │
│  │  │  version 2024-11-20  │  │   └──────────────────────────────┘   │
│  │  │  Scale: Standard     │  │                                      │
│  │  └─────────────────────┘  │   ┌──────────────────────────────┐   │
│  └──────────────────────────┘   │  Cosmos DB Account             │   │
│                                  │  cosmos-<project>-<suffix>     │   │
│                                  │  GlobalDocumentDB | Session    │   │
│   Personalization API            │  Identity: SystemAssigned      │   │
│   ┌────────────────────────┐     │                               │   │
│   │  Application Layer      │     │  ┌──────────────────────┐   │   │
│   │  (App Service / AKS)    │────►│  │  DB: recommendations  │   │   │
│   └────────────────────────┘     │  │                        │   │   │
│          │          │            │  │  ┌──────────────────┐  │   │   │
│          │          │            │  │  │ user-preferences  │  │   │   │
│      OpenAI      AI Search       │  │  │ /userId partition │  │   │   │
│      (chat)    (vector search)   │  │  │ 400 RU/s          │  │   │   │
│                                  │  │  └──────────────────┘  │   │   │
│                                  │  └──────────────────────────┘   │   │
│                                  └──────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── DataPlaneRequests,            │
│  │  log-<project>-<suffix>       │    QueryRuntimeStatistics,       │
│  └──────────────────────────────┘    AllMetrics                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Roles

### Azure OpenAI (GPT-4o)
- Generates personalised product descriptions, recommendation explanations, and chat responses
- **GPT-4o 2024-11-20**: Latest multimodal model supporting text and image inputs
- **Standard scale**: Pay-per-token, no reserved capacity — suitable for variable retail traffic
- Custom subdomain enables direct HTTPS access without public IP exposure

### Azure AI Search (Standard)
- Stores product embeddings for vector similarity search
- Semantic ranker re-ranks results by relevance to natural language queries
- **Standard SKU**: Required for semantic search and vector index features
- 1 replica + 1 partition provides HA baseline; scale for higher QPS

### Cosmos DB (Session Consistency)
- **`recommendations` database**: Hosts user preference and interaction data
- **`user-preferences` container**: Partitioned by `/userId` for horizontal scaling
- **Session consistency**: Optimal balance for per-user read-your-writes guarantee
- **400 RU/s**: Starting throughput — use autoscale for variable load

### Log Analytics
- `DataPlaneRequests`: Tracks all read/write operations for auditing
- `QueryRuntimeStatistics`: Captures slow queries and RU consumption patterns

## Personalization Flow

```
User Request
    │
    ▼
Application Layer
    │
    ├─► Azure AI Search (vector search)
    │       │ Embed query → nearest-neighbor search → candidate products
    │       ▼
    │   Ranked Product List
    │
    ├─► Cosmos DB (user preferences)
    │       │ Fetch purchase history, preferences, blacklists
    │       ▼
    │   User Context
    │
    └─► Azure OpenAI GPT-4o
            │ Merge candidates + user context → personalised ranking + explanations
            ▼
        Personalised Response
```

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI on all services |
| Network | `default_action = Allow` — restrict to VNet/IP for production |
| Data classification | Internal (CAF tag) |
| Monitoring | DataPlaneRequests + QueryRuntimeStatistics + AllMetrics |

## Design Decisions

1. **GPT-4o over GPT-4 Turbo**: 2024-11-20 release has improved instruction following for structured JSON outputs (recommendation lists).
2. **Cosmos DB Session consistency**: Stronger than Eventual but cheaper than Strong; per-session read-your-writes is critical for cart/preference scenarios.
3. **AI Search Standard** required for semantic ranker — Basic tier lacks semantic ranking capability.
4. **`network_acls.default_action = "Allow"`**: Allows deployment without VNet pre-configuration. For production, set to `Deny` and add VNet rules.
