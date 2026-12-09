# Architecture Decision Record — Azure Container Apps Microservices

## Status
Implemented

## Context

Microservices architectures require a runtime that handles per-service scaling, service discovery, ingress routing, and observability without teams managing servers or Kubernetes clusters. Azure Container Apps provides a fully managed serverless container runtime built on Kubernetes and KEDA, with native Dapr integration for microservice communication patterns.

## Architecture Diagram

```
Internet
    │
    ▼  (HTTPS)
┌───────────────────────────────────────────────────────────────────┐
│              Azure Container Apps Environment                     │
│              (VNet-injected: 10.10.0.0/23)                        │
│                                                                   │
│  ┌──────────────────┐  External ingress   ┌──────────────────┐   │
│  │  ca-frontend-*   │──────────────────── │  ca-api-*        │   │
│  │  HTTPS external  │  Internal call      │  HTTP internal   │   │
│  │  Scale: 1–5      │  (service discovery │  Scale: 1–10     │   │
│  └──────────────────┘   via FQDN)         └────────┬─────────┘   │
│                                                    │             │
│                                          ┌─────────▼──────────┐  │
│                                          │  Service Bus KEDA  │  │
│                                          │  worker (scale 0–N)│  │
│                                          └────────────────────┘  │
└───────────────────────────────────────────────────────────────────┘
         │                    │
         ▼                    ▼
  ┌────────────┐      ┌──────────────┐
  │  Azure     │      │  Service Bus │
  │  Container │      │  orders/     │
  │  Registry  │      │  notifications│
  └────────────┘      └──────────────┘
```

## Design Decisions

### AD-001: VNet-Injected Container Apps Environment

**Decision**: Deploy the Container Apps Environment with VNet injection into a dedicated `/23` subnet.

**Rationale**: VNet injection provides network isolation for the internal apps environment, enables connectivity to private resources (databases, Key Vault via private endpoint), and allows NSG control over ingress/egress. A `/23` subnet is the minimum recommended size.

**Consequences**: VNet-injected environments require a `/23` or larger subnet. Delegating to `Microsoft.App/environments` consumes the subnet exclusively.

### AD-002: Dynamic Container Apps via Map Variable

**Decision**: Use a `container_apps` map variable to define all services, generating one `azurerm_container_app` resource per entry.

**Rationale**: Infrastructure-as-code should model the system, not hardcode each service. A map variable lets teams add/remove services by editing `terraform/terraform.tfvars` without modifying HCL. Terraform's `for_each` iterates the map deterministically.

**Consequences**: All services share identical ingress/scaling structure; custom per-service properties (health probes, secrets injection) require either a more complex object type or separate resources.

### AD-003: Service Bus for Async Messaging

**Decision**: Deploy Azure Service Bus Standard with `orders` and `notifications` queues as the default async backbone.

**Rationale**: Microservices should communicate asynchronously where possible to avoid tight coupling. Service Bus provides reliable delivery, dead-letter queues, lock-based processing, and KEDA scalers that auto-scale worker containers based on queue depth.

**Consequences**: Service Bus Standard is required for topics/subscriptions (pub/sub). Basic only supports queues. Premium adds geo-disaster recovery and VNet integration.

### AD-004: User-Assigned Identity for ACR Pull

**Decision**: Container Apps pull images from ACR using managed identity (AcrPull role) — no `imagePullSecrets`.

**Rationale**: Eliminates credential rotation for registry access. Managed identity is the recommended authentication path for Azure Container Registry in production environments.

**Consequences**: ACR `admin_enabled = false` — admin password is unavailable. Use `az acr login` for local development, managed identity for deployed apps.

### AD-005: App Insights + Log Analytics for Observability

**Decision**: Container Apps Environment linked to Log Analytics; App Insights deployed for custom telemetry.

**Rationale**: Container Apps automatically streams system logs to Log Analytics. Application teams can instrument code with App Insights SDK for distributed traces, exceptions, and custom metrics.

**Consequences**: Log Analytics workspace shared across all apps in the environment. Teams can filter by `ContainerAppName` dimension.

## Scaling Architecture

### Horizontal Pod Autoscaling (built-in)

Container Apps natively scales based on:
- **HTTP traffic** (concurrent requests) — built-in
- **CPU/Memory** — built-in
- **KEDA scalers** — custom (Service Bus, Event Hubs, etc.)

```
Queue depth 0     → scale to min_replicas (can be 0)
Queue depth 10    → scale up
Queue depth 100   → scale to max_replicas
```

### Scale to Zero

Services with `min_replicas = 0` scale to zero when idle (consumption pricing). This is ideal for background workers but not user-facing services where cold-start latency matters.

## Security Architecture

| Layer | Control |
|-------|---------|
| Identity | Managed Identity — no static credentials |
| Registry | AcrPull only — no admin |
| Secrets | Key Vault Secrets User RBAC |
| Messaging | Azure Service Bus Data Sender/Receiver RBAC |
| Network | VNet injection, internal-only apps except frontend |
| Audit | ACR registry events, Service Bus operation logs |

## Operational Considerations

### Deploying New Versions

```bash
# Revision-based zero-downtime deployments:
# 1. Push new image to ACR
az acr build --registry <name> --image myapp:v2 .

# 2. Update container app
az containerapp update \
  --name ca-api-<project>-dev \
  --resource-group rg-<project>-dev \
  --image <acr>.azurecr.io/myapp:v2
# New revision created; traffic shifts based on revision mode
```

### Monitoring Queries (KQL)

```kusto
// Container App logs
ContainerAppConsoleLogs_CL
| where ContainerAppName_s == "ca-api-caapps-dev"
| order by TimeGenerated desc

// Request failure rate
AppRequests
| summarize FailureRate = countif(Success == false) / count() * 100
  by bin(TimeGenerated, 5m), AppRoleName
| render timechart
```

## References

- [Microservices with Container Apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/serverless/microservices-with-container-apps)
- [Container Apps networking](https://learn.microsoft.com/en-us/azure/container-apps/networking)
- [Managed identity with Container Apps](https://learn.microsoft.com/en-us/azure/container-apps/managed-identity)
- [KEDA scalers](https://keda.sh/docs/scalers/)
- [Dapr integration](https://learn.microsoft.com/en-us/azure/container-apps/dapr-overview)

---
*Made with IBM Bob — Azure Architecture Accelerator*
