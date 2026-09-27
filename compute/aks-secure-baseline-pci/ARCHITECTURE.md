# Architecture Design Notes — AKS Secure Baseline for PCI-DSS

**Category**: Compute
**Source**: [AKS baseline architecture for PCI-DSS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro)
**Status**: Implemented ✅

---

## 1. Design Goals

1. **PCI-DSS compliance posture** — private cluster, egress control, audit logging ≥ 90 days
2. **No internet-accessible attack surface** — private API server, private ACR, firewall egress
3. **Mandatory egress filtering** — AKS nodes may only reach explicitly allowed FQDNs
4. **Least-privilege identity** — user-assigned managed identity, OIDC workload identity
5. **Automated security hygiene** — Image Cleaner removes unused images, auto-upgrade patches CVEs

---

## 2. PCI-DSS Control Mapping

| PCI Requirement | Implementation |
|-----------------|----------------|
| 1.1 Network controls | Azure Firewall egress, Cilium network policy |
| 1.2.1 Restrict inbound/outbound | Firewall application rules (allow-list) |
| 2.2 System components security | Private cluster, no admin user on ACR |
| 6.3.3 Security patches | AKS auto-upgrade (patch channel) |
| 7.2 Least privilege | RBAC-only, OIDC workload identity |
| 8.3 Strong auth | Azure AD + Azure RBAC, no local accounts |
| 10.1 Audit logs | Diagnostic settings → Log Analytics |
| 10.7 Retain audit logs ≥ 90 days | `log_retention_days = 90` |
| 11.5 Intrusion detection | Azure Defender for Containers (recommended add) |

---

## 3. Network Egress Architecture

```
AKS Node
  │ (UDR: 0.0.0.0/0 → Firewall private IP)
  ▼
Azure Firewall Standard
  ├── ALLOW: *.hcp.<region>.azmk8s.io:443  (AKS API)
  ├── ALLOW: mcr.microsoft.com:443          (Microsoft images)
  ├── ALLOW: management.azure.com:443       (ARM)
  ├── ALLOW: login.microsoftonline.com:443  (AAD)
  ├── ALLOW: *.ods.opinsights.azure.com:443 (Log Analytics)
  └── DENY: all other
```

`outboundType = "userDefinedRouting"` on the AKS cluster tells AKS not to create a public LoadBalancer for egress — all outbound traffic uses the UDR.

---

## 4. Private Cluster Architecture

With `private_cluster_enabled = true`:
- AKS API server gets a private endpoint in the VNet
- `kubectl` commands require connectivity to the VNet (VPN, Bastion, or jump server)
- DNS resolution for the API server FQDN resolves to the private IP

For CI/CD pipelines, use a self-hosted Azure DevOps agent or GitHub Actions runner inside the VNet.

---

## 5. Image Security

**ACR Premium with public access disabled**:
- Nodes pull images via Azure backbone (trusted service access)
- No public IP required from node to registry
- ACR geo-replication available for multi-region deployments

**Image Cleaner** (enabled, 48-hour interval):
- Removes images from nodes that are no longer referenced by running pods
- Reduces attack surface from stale/vulnerable images
- PCI best practice for patching stale software

---

## 6. References

- [AKS PCI-DSS architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-pci/aks-pci-intro)
- [AKS egress control](https://learn.microsoft.com/en-us/azure/aks/limit-egress-traffic)
- [AKS Image Cleaner](https://learn.microsoft.com/en-us/azure/aks/image-cleaner)
- [AKS private cluster](https://learn.microsoft.com/en-us/azure/aks/private-cluster)
