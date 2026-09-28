# Architecture — Pattern #102: Azure Container Apps Jobs

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Job runtime | Container Apps Jobs | Serverless, scale-to-zero; no AKS overhead |
| Scheduled trigger | Cron (`Schedule` type) | Native built-in; no external scheduler needed |
| Event trigger | KEDA `azure-queue` scaler | Decoupled; scales to zero between bursts |
| Identity model | SystemAssigned managed identity | No credential management; RBAC-scoped to storage |
| Log destination | Log Analytics Workspace | Unified query surface for both jobs |
| Storage redundancy | LRS (Standard) | Dev/test default; upgrade to ZRS/GRS for production |
| CPU type | Integer vCPUs | Container Apps Jobs requires whole-number CPU values |

## Architecture Diagram

```
┌─────────────────────────────────────────────────────┐
│                  Resource Group                      │
│                                                      │
│  ┌──────────────────────────────────────────────┐   │
│  │        Container Apps Environment             │   │
│  │  (Log Analytics → cae-<base>)                │   │
│  │                                              │   │
│  │  ┌───────────────────┐  ┌─────────────────┐ │   │
│  │  │  Scheduled Job    │  │  Event Job      │ │   │
│  │  │  (cron trigger)   │  │  (KEDA queue)   │ │   │
│  │  │  SystemAssigned ─────────────────────► │ │   │
│  │  │  Identity         │  │  Identity       │ │   │
│  │  └────────┬──────────┘  └────────┬────────┘ │   │
│  └───────────│─────────────────────│────────────┘   │
│              │  RBAC (Blob Contrib) │                │
│              ▼                     ▼                │
│  ┌───────────────────────────────────────────────┐  │
│  │            Storage Account                    │  │
│  │   [Blob: job-output]   [Queue: job-queue]     │  │
│  └───────────────────────────────────────────────┘  │
│                                                      │
│  ┌──────────────────────┐                           │
│  │  Log Analytics WS    │◄─── Environment logs      │
│  └──────────────────────┘                           │
└─────────────────────────────────────────────────────┘
```

## CAF Tags

| Tag | Value |
|---|---|
| `Project` | `<projectName>` |
| `Environment` | `<environment>` |
| `Owner` | `<owner>` |
| `CostCenter` | `<costCenter>` |
| `ManagedBy` | `Bicep` |
| `Pattern` | `container-apps-jobs` |
