# Microservices with Dapr on AKS

## Summary

Implements the [Microservices with Dapr on AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced) pattern — Azure Kubernetes Service with the Dapr extension, Service Bus pub/sub, Cosmos DB state store, Key Vault Secrets Provider, and Container Registry, all wired via managed identity RBAC.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices-advanced>
- **Article Title**: Advanced AKS microservices architecture

## Category

`compute`

## Status

✅ implemented

## Architecture Overview

- **AKS** — zone-redundant cluster (3 nodes per zone, auto-scaling), Azure CNI, Key Vault Secrets Provider add-on
- **Container Registry** (Standard SKU) — private container images; AKS kubelet has `AcrPull`
- **Service Bus Standard** — `orders` topic with `microservice-consumer` subscription for Dapr pub/sub
- **Cosmos DB Serverless** — `dapr-state` database and `statestore` container for Dapr state management
- **Key Vault** — Dapr secret store via `azureKeyvaultSecretsProvider` add-on
- **Log Analytics** — kube-apiserver and kube-controller-manager diagnostic logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| AKS Cluster | `aks-<project>-<env>-<suffix>` | Zones 1-2-3, auto-scale |
| Container Registry | `cr<project><suffix>` | Standard SKU |
| Service Bus Namespace | `sb-<project>-<env>-<suffix>` | Standard SKU |
| Cosmos DB Account | `cosmos-<project>-<suffix>` | Serverless, SQL API |
| Key Vault | `kv-<project>-<suffix>` | RBAC mode. Bicep shortens names over 24 characters using a hash of the full name. |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.ContainerService`, `Microsoft.ContainerRegistry`, `Microsoft.ServiceBus`, `Microsoft.DocumentDB`, `Microsoft.KeyVault` registered
- Dapr extension installed post-deployment: `az k8s-extension create --cluster-type managedClusters --extension-type Microsoft.Dapr`

## Usage — Terraform

```bash
cd compute/aks-dapr-microservices
terraform init
terraform plan -var="project_name=mydapr" -var="environment=dev"
terraform apply -var="project_name=mydapr" -var="environment=dev"
```

## Post-Deployment — Install Dapr

```bash
az k8s-extension create \
  --cluster-type managedClusters \
  --cluster-name <aks-name> \
  --resource-group <rg-name> \
  --name dapr \
  --extension-type Microsoft.Dapr
```

## Security Considerations

- AKS kubelet identity: `AcrPull` on ACR, `Azure Service Bus Data Owner` on SB, `Cosmos DB Built-in Data Contributor`
- Key Vault Secrets Provider uses CSI driver with secret rotation enabled
- Key Vault RBAC mode; `azureKeyvaultSecretsProvider` identity assigned `Key Vault Secrets User`
- Container images pulled without admin credentials (managed identity AcrPull)

## Cost Considerations

- AKS: ~$200/month for 3× D4s_v3 system nodes
- ACR Standard: ~$20/month
- Service Bus Standard: ~$10/month base
- Cosmos DB Serverless: pay-per-request

## Known Gaps

- Dapr component CRDs (StateStore, PubSub, SecretStore) not deployed — apply after cluster creation
- Workload Identity (OIDC + federated credentials) not configured — preferred over kubelet identity for fine-grained pod access
- Nginx ingress controller not configured — add via Helm after deployment
