# Azure OpenAI Chat Baseline - Architecture Details

## Implementation scope

The [document generation variant](DOCUMENT_GENERATION.md) adds an Entra-authorized export path, validates retrieved passages against model citations and stores Word output in a separate private container.

### Word export request

```mermaid
flowchart LR
    Client["Caller with Documents.Generate role"] -->|Brief and Entra token| API["Flask export route"]
    API -->|Retrieve passages| Search["Azure AI Search"]
    API -->|Read prior export| Blob["Private generated-documents container"]
    API -->|Brief and passages on cache miss| Model["Azure OpenAI"]
    Model -->|Draft and quotes| Check["Validate quotes against passages"]
    Check -->|Render DOCX and conditionally store| Blob
    Blob -->|Saved document| API
    API -->|DOCX download| Client
```

Requests repeat authorization and retrieval. Concurrent writers select a single stored document for the same caller, brief, corpus evidence and model configuration. A rejected draft returns an error before storage. [Export behavior and limits](DOCUMENT_GENERATION.md)

The remaining diagrams describe the larger design considered for the chat baseline, including streaming, vector ingestion, caching, autoscaling and multi-region recovery. The checked-in chat app uses synchronous requests, text search and Cosmos DB history. The starter guide and model inventory identify its current resources, models and regions. [Starter guide](README.md) · [Bicep guide](bicep/README.md) · [Model inventory](../MODEL_INVENTORY.md)

## Original target architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           User / Client                                  │
│                                                                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                  │
│  │   Browser    │  │  Mobile App  │  │   API Client │                  │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘                  │
│         │                  │                  │                           │
└─────────┼──────────────────┼──────────────────┼───────────────────────────┘
          │                  │                  │
          │                  │                  │ HTTPS
          ▼                  ▼                  ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                        Azure App Service                                 │
│                                                                           │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │              Chat Web Application (Python/Flask)                │    │
│  │                                                                  │    │
│  │  • User Interface                                               │    │
│  │  • Session Management                                           │    │
│  │  • Request Orchestration                                        │    │
│  │  • Response Streaming                                           │    │
│  └────────────────────────────────────────────────────────────────┘    │
│                                                                           │
│         Managed Identity ──────────────────────────────┐                │
└─────────────────────────────────────────────────────────┼────────────────┘
                                                          │
                    ┌─────────────────────────────────────┼────────────────┐
                    │                                     │                │
                    ▼                                     ▼                ▼
        ┌───────────────────┐              ┌──────────────────┐  ┌────────────────┐
        │  Azure OpenAI     │              │ Azure Cognitive  │  │  Cosmos DB     │
        │  Service          │              │ Search           │  │                │
        │                   │              │                  │  │ • Chat History │
        │ • GPT-4           │◄─────────────│ • Vector Search  │  │ • Sessions     │
        │ • GPT-3.5-turbo   │  Embeddings  │ • Semantic Rank  │  │ • User Data    │
        │ • Embeddings      │              │ • Custom Scoring │  └────────────────┘
        └───────────────────┘              └──────────────────┘
                │                                    │
                │                                    │
                │                                    │ Index Documents
                │                                    ▼
                │                          ┌──────────────────┐
                │                          │ Storage Account  │
                │                          │                  │
                │                          │ • Documents      │
                │                          │ • Embeddings     │
                │                          │ • Metadata       │
                │                          └──────────────────┘
                │
                │ Content Filtering
                ▼
        ┌───────────────────┐
        │ Azure Content     │
        │ Safety (Optional) │
        │                   │
        │ • Hate            │
        │ • Violence        │
        │ • Self-harm       │
        │ • Sexual          │
        └───────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                     Supporting Services                                  │
│                                                                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                  │
│  │  Key Vault   │  │ App Insights │  │ Log Analytics│                  │
│  │              │  │              │  │              │                  │
│  │ • API Keys   │  │ • Telemetry  │  │ • Logs       │                  │
│  │ • Secrets    │  │ • Metrics    │  │ • Queries    │                  │
│  └──────────────┘  └──────────────┘  └──────────────┘                  │
└─────────────────────────────────────────────────────────────────────────┘
```

## Request Flow

### Chat Completion Flow

```
1. User Input
   │
   ▼
2. App Service receives request
   │
   ├─► Check session in Cosmos DB
   │   └─► Load chat history
   │
   ├─► Query Cognitive Search (RAG)
   │   ├─► Generate embedding for query
   │   ├─► Vector search for relevant documents
   │   └─► Return top-k results
   │
   ├─► Build prompt with context
   │   ├─► System message
   │   ├─► Chat history
   │   ├─► Retrieved documents
   │   └─► User query
   │
   ├─► Content Safety check (optional)
   │   └─► Filter harmful content
   │
   ├─► Call Azure OpenAI
   │   ├─► Send prompt to GPT model
   │   ├─► Stream response
   │   └─► Apply content filters
   │
   ├─► Save to Cosmos DB
   │   ├─► Store user message
   │   ├─► Store assistant response
   │   └─► Update session metadata
   │
   └─► Return response to user
       └─► Stream tokens in real-time
```

## Component Details

### Azure OpenAI Service

The Terraform entry point creates `gpt-4o` version `2024-11-20` and `text-embedding-3-large` version `1` using regional Standard capacity. The shipped Python sample uses the chat deployment and text search. A vector ingestion/query pipeline must use the same embedding model and dimensions as its index. [Current model inventory](../MODEL_INVENTORY.md)

**Configuration:**
- **Temperature**: 0.7 (balanced creativity/consistency)
- **Max Tokens**: 800-1500 (response length limit)
- **Top P**: 0.95 (nucleus sampling)
- **Frequency Penalty**: 0.0 (no repetition penalty)
- **Presence Penalty**: 0.0 (no topic penalty)

### Azure Cognitive Search

**Index Schema:**
```json
{
  "name": "documents-index",
  "fields": [
    {
      "name": "id",
      "type": "Edm.String",
      "key": true
    },
    {
      "name": "content",
      "type": "Edm.String",
      "searchable": true,
      "analyzer": "en.microsoft"
    },
    {
      "name": "contentVector",
      "type": "Collection(Edm.Single)",
      "searchable": true,
      "dimensions": 3072,
      "vectorSearchConfiguration": "vector-config"
    },
    {
      "name": "title",
      "type": "Edm.String",
      "searchable": true
    },
    {
      "name": "metadata",
      "type": "Edm.String"
    },
    {
      "name": "lastModified",
      "type": "Edm.DateTimeOffset"
    }
  ],
  "vectorSearch": {
    "algorithmConfigurations": [
      {
        "name": "vector-config",
        "kind": "hnsw",
        "hnswParameters": {
          "m": 4,
          "efConstruction": 400,
          "efSearch": 500,
          "metric": "cosine"
        }
      }
    ]
  }
}
```

**Search Strategy:**
1. **Hybrid Search**: Combine vector and keyword search
2. **Semantic Ranking**: Re-rank results using semantic models
3. **Top-K Retrieval**: Return 3-5 most relevant documents
4. **Score Threshold**: Filter results below relevance threshold

### Cosmos DB Schema

**Chat Sessions Collection:**
```json
{
  "id": "session-uuid",
  "userId": "user-id",
  "sessionId": "session-uuid",
  "createdAt": "2024-01-01T00:00:00Z",
  "lastActivity": "2024-01-01T00:30:00Z",
  "messages": [
    {
      "id": "msg-uuid",
      "role": "user",
      "content": "User message",
      "timestamp": "2024-01-01T00:00:00Z",
      "tokens": 10
    },
    {
      "id": "msg-uuid",
      "role": "assistant",
      "content": "Assistant response",
      "timestamp": "2024-01-01T00:00:05Z",
      "tokens": 50,
      "model": "gpt-4o",
      "sources": ["doc-1", "doc-2"]
    }
  ],
  "metadata": {
    "totalTokens": 1500,
    "messageCount": 20,
    "model": "gpt-4o"
  },
  "ttl": 2592000
}
```

**Partitioning Strategy:**
- Partition Key: `/userId` or `/sessionId`
- Enables efficient queries by user
- Supports session isolation
- Optimizes throughput distribution

### App Service Application

**Technology Stack:**
```
Runtime: Python 3.11
Framework: Flask or FastAPI
Frontend: React or Vue.js (SPA)
WebSocket: For streaming responses
Authentication: Azure AD (optional)
```

**Application Structure:**
```
app/
├── main.py                 # Application entry point
├── routes/
│   ├── chat.py            # Chat endpoints
│   ├── history.py         # History management
│   └── health.py          # Health checks
├── services/
│   ├── openai_service.py  # OpenAI integration
│   ├── search_service.py  # Cognitive Search
│   ├── cosmos_service.py  # Cosmos DB operations
│   └── content_safety.py  # Content filtering
├── models/
│   ├── chat_message.py    # Message models
│   └── session.py         # Session models
├── utils/
│   ├── auth.py            # Authentication
│   ├── config.py          # Configuration
│   └── logging.py         # Logging setup
└── static/
    └── index.html         # Frontend SPA
```

## Security Architecture

### Identity and Access

```
┌─────────────────────────────────────────────────────────┐
│                  Azure Active Directory                  │
│                                                           │
│  ┌────────────────────────────────────────────────┐    │
│  │         Managed Identities                      │    │
│  │                                                  │    │
│  │  App Service ──► System-Assigned Identity       │    │
│  │                                                  │    │
│  │  Permissions:                                    │    │
│  │  • Cognitive Services OpenAI User               │    │
│  │  • Search Index Data Reader                     │    │
│  │  • Cosmos DB Data Contributor                   │    │
│  │  • Key Vault Secrets User                       │    │
│  │  • Storage Blob Data Reader                     │    │
│  └────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
```

### Network Security

**Private Endpoint Architecture:**
```
┌─────────────────────────────────────────────────────────┐
│                    Virtual Network                       │
│                                                           │
│  ┌──────────────────────────────────────────────┐       │
│  │         App Service Subnet                    │       │
│  │         (VNet Integration)                    │       │
│  │                                               │       │
│  │  ┌──────────────┐                            │       │
│  │  │ App Service  │                            │       │
│  │  └──────┬───────┘                            │       │
│  │         │                                     │       │
│  └─────────┼─────────────────────────────────────┘       │
│            │                                              │
│  ┌─────────┼─────────────────────────────────────┐       │
│  │         │  Private Endpoint Subnet            │       │
│  │         │                                      │       │
│  │         ├──► OpenAI Private Endpoint          │       │
│  │         ├──► Search Private Endpoint          │       │
│  │         ├──► Cosmos DB Private Endpoint       │       │
│  │         ├──► Key Vault Private Endpoint       │       │
│  │         └──► Storage Private Endpoint         │       │
│  │                                                │       │
│  └────────────────────────────────────────────────┘       │
│                                                           │
│  ┌────────────────────────────────────────────────┐      │
│  │         Network Security Group                  │      │
│  │                                                  │      │
│  │  Inbound Rules:                                 │      │
│  │  • Allow HTTPS from Internet                    │      │
│  │  • Allow VNet traffic                           │      │
│  │                                                  │      │
│  │  Outbound Rules:                                │      │
│  │  • Allow to Private Endpoints                   │      │
│  │  • Deny Internet (except Azure services)        │      │
│  └────────────────────────────────────────────────┘      │
└─────────────────────────────────────────────────────────┘
```

## RAG Pattern Implementation

### Document Ingestion Pipeline

```
1. Document Upload
   │
   ▼
2. Storage Account
   │
   ├─► Blob trigger
   │
   ▼
3. Processing Function
   │
   ├─► Extract text
   ├─► Chunk documents (500-1000 tokens)
   ├─► Generate embeddings (OpenAI)
   │
   ▼
4. Index in Cognitive Search
   │
   ├─► Store content
   ├─► Store embeddings
   └─► Store metadata
```

### Query Processing

```
User Query: "What is the refund policy?"
   │
   ▼
1. Generate Query Embedding
   └─► OpenAI text-embedding-3-large
   
2. Vector Search
   ├─► Search by embedding similarity
   ├─► Apply filters (date, category)
   └─► Return top 5 results
   
3. Semantic Reranking
   ├─► Use semantic ranker
   ├─► Consider query intent
   └─► Return top 3 results
   
4. Build Context
   ├─► Combine retrieved documents
   ├─► Add metadata
   └─► Format for prompt
   
5. Generate Response
   ├─► System: "Use provided context"
   ├─► Context: Retrieved documents
   ├─► History: Previous messages
   └─► Query: User question
```

## Prompt Engineering

### System Message Template

```
You are a helpful AI assistant. Your role is to answer questions based on the provided context.

Guidelines:
1. Use ONLY the information from the provided context
2. If the answer is not in the context, say "I don't have that information"
3. Cite sources when possible
4. Be concise and accurate
5. Maintain a professional and friendly tone

Context:
{retrieved_documents}

Chat History:
{chat_history}

User Question:
{user_query}
```

### Response Format

```json
{
  "response": "Based on the refund policy document...",
  "sources": [
    {
      "title": "Refund Policy",
      "excerpt": "Relevant excerpt...",
      "confidence": 0.95
    }
  ],
  "model": "gpt-4o",
  "tokens": {
    "prompt": 500,
    "completion": 150,
    "total": 650
  }
}
```

## Monitoring and Observability

### Key Metrics

**OpenAI Metrics:**
- Requests per minute
- Token usage (prompt + completion)
- Latency (p50, p95, p99)
- Error rate
- Throttling events

**Search Metrics:**
- Queries per second
- Search latency
- Index size
- Document count
- Failed queries

**Cosmos DB Metrics:**
- Request units consumed
- Throttling (429 errors)
- Latency
- Storage used
- Document count

**Application Metrics:**
- Request rate
- Response time
- Error rate
- Active sessions
- Concurrent users

### Logging Strategy

```
Application Insights
├── Traces
│   ├── User queries (sanitized)
│   ├── Search results
│   ├── OpenAI requests/responses
│   └── Error details
│
├── Metrics
│   ├── Custom metrics
│   ├── Performance counters
│   └── Dependency tracking
│
└── Exceptions
    ├── Application errors
    ├── API failures
    └── Timeout events
```

## Performance Optimization

### Caching Strategy

```
1. Response Caching
   ├── Cache common queries
   ├── TTL: 1 hour
   └── Invalidate on document updates

2. Embedding Caching
   ├── Cache query embeddings
   ├── TTL: 24 hours
   └── Reduce OpenAI calls

3. Search Results Caching
   ├── Cache search results
   ├── TTL: 30 minutes
   └── Reduce search queries
```

### Scaling Configuration

**App Service:**
- Auto-scale rules based on CPU/memory
- Min instances: 2 (for availability)
- Max instances: 10 (cost control)
- Scale-out threshold: 70% CPU
- Scale-in threshold: 30% CPU

**Cosmos DB:**
- Autoscale: 400-4000 RU/s
- Partition strategy: By userId
- Indexing: Optimized for queries
- TTL: 30 days for old sessions

**Cognitive Search:**
- Replicas: 2 (for availability)
- Partitions: 1-3 (based on data size)
- Query throttling: Implement client-side
- Index optimization: Regular maintenance

## Disaster Recovery

### Backup Strategy

```
Cosmos DB
├── Continuous backup (7-30 days)
├── Point-in-time restore
└── Geo-redundant storage

Cognitive Search
├── Index snapshots (manual)
├── Re-indexing capability
└── Document source in Storage

Storage Account
├── Geo-redundant storage (GRS)
├── Soft delete (7-14 days)
└── Versioning enabled

Application
├── Source control (Git)
├── CI/CD pipelines
└── Infrastructure as Code
```

### Multi-Region Deployment

```
Primary Region (East US)
├── All services deployed
├── Active-active for reads
└── Active-passive for writes

Secondary Region (West US)
├── Read replicas
├── Failover capability
└── Disaster recovery
```

## Cost Optimization Strategies

1. **Model Selection**: Evaluate the regional models in the [model inventory](../MODEL_INVENTORY.md) against representative traffic and the approved budget
2. **Token Management**: Limit context window size
3. **Caching**: Reduce redundant API calls
4. **Batch Processing**: Process documents in batches
5. **Autoscaling**: Scale down during off-hours
6. **Reserved Capacity**: For predictable workloads
7. **Monitoring**: Track and optimize token usage

## Future Enhancements

- Fine-tuning custom models
- Multi-modal support (images, audio)
- Advanced prompt chaining
- Function calling integration
- Streaming improvements
- Multi-language support
- Advanced analytics dashboard
- A/B testing framework
