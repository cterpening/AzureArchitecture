# Architecture Design Notes — AKS Microservices with Istio Service Mesh

**Category**: Compute
**Source**: [AKS microservices architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-microservices/aks-microservices)
**Status**: Implemented ✅

---

## 1. Design Goals

1. **Service-to-service mTLS** — no unencrypted intra-cluster traffic
2. **Traffic management** — canary, A/B, circuit breaking via Istio VirtualService/DestinationRule
3. **Zero-trust pod networking** — Cilium network policy enforces least-privilege at L4
4. **Workload Identity** — pods get Azure RBAC tokens without stored secrets
5. **Zone redundancy** — nodes spread across three availability zones

---

## 2. Service Mesh Architecture

### Istio Managed Add-on

The AKS Istio add-on (`service_mesh_profile.mode = "Istio"`) installs Istio components managed by Microsoft:
- **istiod** (control plane) — certificate authority, xDS config server
- **Envoy sidecars** — automatically injected into pods in labelled namespaces
- **Ingress Gateway** — external LoadBalancer service replacing NGINX/Traefik ingress

### mTLS Enforcement

```
Service A (Envoy) ──[mTLS]──▶ Service B (Envoy)
                                     │
                              istiod CA issues
                              SPIFFE certificates
```

Enable strict mTLS across a namespace:
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: production
spec:
  mtls:
    mode: STRICT
```

### Traffic Management Example

Canary deployment splitting 90% / 10% traffic:
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: my-service
spec:
  hosts: [my-service]
  http:
  - route:
    - destination: { host: my-service, subset: v1 }
      weight: 90
    - destination: { host: my-service, subset: v2 }
      weight: 10
```

---

## 3. Network Architecture

### Azure CNI Overlay + Cilium

| Feature | Value |
|---------|-------|
| Network plugin | azure (overlay mode) |
| Network policy | cilium |
| Pod IP range | From dedicated pod subnet |
| Node IP range | From node subnet |
| kube-proxy replacement | eBPF (Cilium) |

**Overlay mode** separates pod IP space from VNet — pods get IPs from the pod subnet CIDR but they are encapsulated (VXLAN) and not directly routable from outside the cluster. This eliminates IP exhaustion vs. standard Azure CNI.

### Node Pool Design

| Pool | Purpose | Taints | Zones |
|------|---------|--------|-------|
| `system` | kube-system, Istio control plane | `CriticalAddonsOnly=true:NoSchedule` | 1,2,3 |
| `user` | Application microservices | none | 1,2,3 |

---

## 4. Identity Architecture

### Workload Identity (OIDC)

```
Pod requests token from
Azure AD via OIDC federation
        │
        ▼
Azure AD returns short-lived
access token (no stored secret)
        │
        ▼
Pod accesses Key Vault / Storage /
Service Bus with token
```

Enable on a service account:
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: my-service
  annotations:
    azure.workload.identity/client-id: "<managed-identity-client-id>"
```

---

## 5. Observability

Container Insights provides:
- Node/pod CPU, memory, disk metrics
- Live container logs in Log Analytics
- Recommended alerts for node NotReady, pod CrashLoopBackOff

Istio adds:
- Envoy access logs → Log Analytics
- Distributed traces via OpenTelemetry integration
- Kiali dashboard (deploy separately) for mesh topology

---

## 6. CAF Naming

| Resource | Pattern | Example |
|----------|---------|---------|
| AKS Cluster | `aks-<workload>-<env>-<suffix>` | `aks-aksmesh-prod-abc123` |
| ACR | `acr<workload><suffix>` | `acraksmeshabc123` |
| Key Vault | `kv-<workload>-<env>-<suffix>` | `kv-aksmesh-prod-abc123` |
| Identity | `id-<workload>-<env>-<suffix>` | `id-aksmesh-prod-abc123` |

---

## 7. References

- [Istio add-on for AKS](https://learn.microsoft.com/en-us/azure/aks/istio-about)
- [Azure CNI Overlay networking](https://learn.microsoft.com/en-us/azure/aks/azure-cni-overlay)
- [AKS workload identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
- [Cilium network policy on AKS](https://learn.microsoft.com/en-us/azure/aks/use-cilium-network-policy)
