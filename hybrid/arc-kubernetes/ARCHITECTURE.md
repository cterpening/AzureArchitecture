# Architecture — Azure Arc-enabled Kubernetes

## Pattern
Unified management plane extending Azure control plane to external Kubernetes clusters.

## Components

```
On-premises / Other Cloud
  ┌─────────────────────────┐
  │  Kubernetes Cluster     │
  │  Arc Agent (Pod)        │◄──── az connectedk8s connect
  └──────────┬──────────────┘
             │ HTTPS outbound
             ▼
         Azure Arc
  ┌──────────────────────────────┐
  │  Connected Cluster Resource  │
  │  Azure Monitor               │
  │  GitOps (Flux)               │
  │  Azure Policy                │
  │  Defender for Containers     │
  └──────────────────────────────┘
```

## Key Design Decisions

1. **System-assigned identity** on Arc resource for Azure RBAC
2. **Azure RBAC** enabled on cluster (replaces K8s native RBAC optionally)
3. **GitOps Flux** extension for declarative config management
4. **Log Analytics** for Container Insights

## Security

- All Arc agent traffic is outbound HTTPS — no inbound firewall rules needed
- Cluster credentials never stored in Azure; agent uses certificate rotation
- Azure Policy can enforce pod security standards
