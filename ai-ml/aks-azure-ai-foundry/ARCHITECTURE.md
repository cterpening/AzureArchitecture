# Architecture Design Notes — AKS with Azure AI Foundry

**Category**: AI/ML
**Source**: [Azure OpenAI chat baseline with AKS](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-baseline-landing-zone)
**Status**: Implemented ✅

---

## 1. Design Goals

1. **Zero stored secrets** — OIDC workload identity replaces API keys for all Azure service calls
2. **Flexible inference** — CPU for Azure OpenAI API calls; optional GPU for self-hosted models
3. **Prompt auditability** — RequestResponse logs to Log Analytics for compliance
4. **Separation of concerns** — system pool for control plane; cpu-workers + gpu pools for workloads

---

## 2. Workload Identity Flow

```
1. Pod starts with ServiceAccount annotated with managed identity client ID
2. AKS OIDC issuer issues pod JWT token
3. Pod requests Azure AD token via federated credential exchange
4. Azure AD returns short-lived access token (no stored secret)
5. Pod calls Azure OpenAI / Key Vault using the access token
```

Configure a service account for workload identity:
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: ai-inference-sa
  namespace: inference
  annotations:
    azure.workload.identity/client-id: "<managed-identity-client-id>"
    azure.workload.identity/tenant-id: "<tenant-id>"
```

Pod labels:
```yaml
spec:
  serviceAccountName: ai-inference-sa
  labels:
    azure.workload.identity/use: "true"
```

---

## 3. GPU Node Pool Architecture

The GPU node pool uses `Standard_NC6s_v3` (NVIDIA V100) with:
- Taint `nvidia.com/gpu=true:NoSchedule` — only GPU-requesting pods schedule here
- Label `accelerator=nvidia-gpu` for node selector
- 256 GB OS disk for large model weights

Deploy NVIDIA device plugin:
```bash
kubectl apply -f https://raw.githubusercontent.com/NVIDIA/k8s-device-plugin/v0.14.0/nvidia-device-plugin.yml
```

Pod resource request for GPU:
```yaml
resources:
  limits:
    nvidia.com/gpu: 1
```

---

## 4. OpenAI Observability

Diagnostic logs enabled:
- `Audit` — who called what endpoint, authentication events
- `RequestResponse` — full prompt/completion log (contains PII — handle with care)

KQL query for token usage trending:
```kusto
AzureDiagnostics
| where ResourceType == "ACCOUNTS" and Category == "RequestResponse"
| extend tokens = toint(parse_json(properties_s).usage.total_tokens)
| summarize TotalTokens=sum(tokens) by bin(TimeGenerated, 1h)
| render timechart
```

---

## 5. Cost Architecture

| Component | Cost Driver | Optimization |
|-----------|-------------|--------------|
| Azure OpenAI | Token consumption | Use embeddings cache; batch requests |
| GPU Node Pool | ~$3.50/hr per NC6s_v3 | Disable when not needed; use spot |
| CPU Workers | Standard_D4s_v3 ~$0.19/hr | Autoscale to zero for dev |
| ACR Premium | $0.167/day | Switch to Standard for dev |

---

## 6. References

- [Azure OpenAI service RBAC](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/role-based-access-control)
- [AKS OIDC workload identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
- [NVIDIA GPU on AKS](https://learn.microsoft.com/en-us/azure/aks/gpu-cluster)
