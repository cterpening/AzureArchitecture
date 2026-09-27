# Architecture — Microservices with Dapr on AKS

## Design Goals

| Goal | Mechanism |
|---|---|
| Service-to-service communication | Dapr service invocation sidecar |
| Asynchronous pub/sub | Dapr pub/sub component → Service Bus |
| Distributed state management | Dapr state store → Cosmos DB |
| Secret management | Dapr secret store → Key Vault CSI driver |
| Image provenance | Private ACR with AcrPull RBAC |

## Architecture Diagram

```
                    ┌──────────────────────────────┐
                    │  AKS Cluster                 │
                    │  aks-<project>-<env>         │
                    │                              │
                    │  ┌─────────────────────┐     │
                    │  │ Microservice Pod     │     │
                    │  │ ┌─────┐ ┌────────┐  │     │
                    │  │ │ App │ │ Dapr   │  │     │
                    │  │ │     │ │sidecar │  │     │
                    │  │ └──┬──┘ └───┬────┘  │     │
                    │  └───│─────────│───────┘     │
                    │      │ REST    │ gRPC         │
                    └──────│─────────│─────────────┘
                           │         │
              ┌────────────┘         └───────────────┐
              │                                       │
              ▼ Pub/Sub                               ▼ State
  ┌───────────────────────┐           ┌───────────────────────┐
  │  Service Bus Standard │           │  Cosmos DB Serverless  │
  │  orders topic         │           │  dapr-state/statestore │
  └───────────────────────┘           └───────────────────────┘
                                                │
                                                ▼ Secrets
                                     ┌───────────────────────┐
                                     │  Key Vault            │
                                     │  CSI SecretStore      │
                                     └───────────────────────┘
```

## Dapr Building Blocks Used

| Building Block | Backend | Dapr Component Type |
|---|---|---|
| State Management | Cosmos DB | `state.azure.cosmosdb` |
| Pub/Sub | Service Bus | `pubsub.azure.servicebus.topics` |
| Secrets | Key Vault | `secretstores.azure.keyvault` |

## RBAC Summary

| Identity | Resource | Role |
|---|---|---|
| AKS kubelet | ACR | AcrPull |
| AKS kubelet | Service Bus | Azure Service Bus Data Owner |
| AKS kubelet | Cosmos DB | Cosmos DB Built-in Data Contributor |
| KV Secrets Provider | Key Vault | Key Vault Secrets User |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
