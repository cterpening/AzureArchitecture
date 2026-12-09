# Architecture: Azure Functions Durable (Fan-out/Fan-in)

## Durable Functions Patterns

| Pattern | Description |
|---|---|
| Function chaining | Sequential execution, output of each → input of next |
| **Fan-out/fan-in** | Parallel execution of N tasks, aggregate all results |
| Async HTTP API | Long-running job with status polling endpoint |
| Monitor | Recurring polling loop with adaptive intervals |
| Human interaction | Wait for external event (approval workflow) |
| Aggregator | Stateful event accumulation over time |

## Fan-out/Fan-in Architecture

```
HTTP Trigger (Client Function)
   │  POST /api/orchestrators/FanOutOrchestrator
   │  Response: 202 + statusQueryGetUri
   ▼
Orchestrator Function (runs in Durable Task Framework)
   │
   ├─ context.call_activity("ProcessItem", "item1")  ─┐
   ├─ context.call_activity("ProcessItem", "item2")  ─┤ Parallel
   └─ context.call_activity("ProcessItem", "item3")  ─┘
                                                       │
   context.task_all([task1, task2, task3])  ◄──────────┘
   Wait for ALL activities to complete
   │
   ▼
Return aggregated results → stored in orchestration history
   │
   ▼
Client polls statusQueryGetUri → 200 + runtimeStatus: "Completed"
```

## Task Hub Architecture

```
Storage Account (stdurfndev)
├─ Table: DurableFanOutHubInstances  (orchestration state)
├─ Table: DurableFanOutHubHistory    (execution history)
├─ Queue: DurableFanOutHubControl-0  (orchestrator messages)
├─ Queue: DurableFanOutHubWorkitems  (activity messages)
└─ Blob:  DurableFanOutHub/          (large payload storage)
```

## Component Diagram

```
┌────────────────────────────────────────────────────────┐
│ Azure Function App (func-durfn-dev)                     │
│                                                         │
│  [HTTP Trigger] ──► [Orchestrator]                      │
│                          │                              │
│                          ├── [Activity: ProcessItem]    │
│                          ├── [Activity: ProcessItem]    │
│                          └── [Activity: ProcessItem]    │
│                                                         │
│  State / Replay ◄──────► Storage Account (task hub)    │
│  Telemetry ────────────► App Insights → Log Analytics   │
└────────────────────────────────────────────────────────┘
```

## Execution Model

1. **Replay-based**: Orchestrators are replayed from history on each checkpoint — code must be deterministic (no DateTime.Now, random, I/O).
2. **Activities**: Non-deterministic work (API calls, DB queries) happens in activity functions which are reliable and can be retried.
3. **Checkpointing**: After each `yield`/`await`, orchestrator state is saved to storage before proceeding.

## Security Architecture

| Control | Implementation |
|---|---|
| HTTPS | Enforced on Function App |
| Identity | SystemAssigned (credential-less backend access) |
| Storage | TLS 1.2+, LRS for task hub |
| Telemetry | Workspace-based App Insights (no sampling by default) |
| CAF tagging | All 6 mandatory tags applied |

## Optional document processing flow

With a trained classifier ID, Service Bus starts a Durable Functions instance for an immutable input blob. Activities submit PDF or TIFF files to Azure Document Intelligence and store validated page ranges, class labels, confidence and review routes in Cosmos DB. [Classification workflow and tests](examples/classification/README.md)
