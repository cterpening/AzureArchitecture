# Architecture — Azure Deployment Environments

## Pattern
Self-service infrastructure provisioning with governance guardrails for development teams.

## Components

```
┌─────────────────────────────────────────────┐
│              Dev Center                      │
│  ┌─────────────────────────────────────────┐│
│  │  Catalog (GitHub/ADO)                   ││
│  │  Environment Types (dev/test/prod)      ││
│  └─────────────────────────────────────────┘│
│  ┌─────────────────────────────────────────┐│
│  │  Project A                              ││
│  │    Dev quotas, RBAC                     ││
│  └─────────────────────────────────────────┘│
└─────────────────────────────────────────────┘
```

## Key Design Decisions

1. **System-assigned identity** on Dev Center for ARM deployments
2. **Project-level quotas** cap runaway environment sprawl
3. **Environment types** map to Azure subscriptions for isolation
4. **Catalog** stores IaC templates under version control

## Security

- Managed identity — no stored credentials
- Role assignments per project (Deployment Environments User)
- Environment type policies restrict which subscriptions can be used
