# Architecture — Azure Container Instances

## Pattern
Serverless container execution for event-driven, batch, and sidecar workloads.

## Key Design Decisions

1. **System identity** — for Azure Container Registry pull and Key Vault access
2. **OnFailure restart policy** — suitable for batch jobs
3. **Public IP** — for internet-accessible web apps; use private for internal
4. **Multi-container groups** — sidecar pattern for logging/monitoring proxies
