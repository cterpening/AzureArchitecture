# Architecture — Pattern #105: Azure Arc-Enabled Kubernetes

## Design

Azure Arc projects an external Kubernetes cluster into Azure Resource Manager, enabling centralized policy, GitOps, monitoring, and RBAC without migrating workloads. The Flux v2 extension provides pull-based GitOps reconciliation from a Git repository.

## Component Diagram

```
  On-Premises / Other Cloud
  ┌──────────────────────────┐
  │  Kubernetes Cluster      │
  │  (any distribution)      │
  │                          │
  │  Arc Agent Pods          │◄──── agent_public_key_certificate
  └──────────┬───────────────┘
             │  HTTPS outbound
             ▼
┌────────────────────────────────────────────────────┐
│  Azure — Resource Group                             │
│                                                     │
│  ┌──────────────────────┐  ┌────────────────────┐  │
│  │  Arc Connected       │  │  Flux GitOps       │  │
│  │  Cluster (ARM rep.)  │  │  Extension         │  │
│  │  SystemAssigned MSI  │  │  (stable train)    │  │
│  └──────────┬───────────┘  └────────────────────┘  │
│             │                                       │
│  ┌──────────▼───────────┐                          │
│  │  Log Analytics       │ ◄── AuditAdmin, Guard    │
│  │  Workspace           │     AllMetrics           │
│  └──────────────────────┘                          │
└────────────────────────────────────────────────────┘
```

## Security Model

| Concern | Control |
|---|---|
| Agent auth | Public key certificate — private key stays on cluster |
| Identity | System-assigned MSI for Azure-side operations |
| GitOps | Flux pulls from repo; no inbound ports required |
| Logs | Audit and guard events forwarded to Log Analytics |

## Key Design Decisions

- **Flux stable train**: Tracks the latest stable Flux v2 release automatically.
- **null version**: Allows the extension to auto-upgrade; pin a version in production if change control requires it.
- **AuditAdmin logs**: Captures privileged API server calls for compliance auditing.
