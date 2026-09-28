# Architecture — Application Gateway WAF v2

## Design Decisions

- **WAF_v2 SKU with OWASP 3.2**: Provides Layer 7 protection against web application attacks, automated bots, and CVE exploits directly at the edge before traffic reaches internal workloads.
- **Prevention Mode**: Actively enforces HTTP transaction inspection and terminates requests matching attack signatures.
- **Dedicated Subnet Architecture**: Allocates a separate `10.0.1.0/24` subnet strictly for the Application Gateway infrastructure, ensuring address pool capacity for dynamic scaling.
- **User-Assigned Managed Identity Integration**: Prepared for zero-trust Key Vault integration to automatically fetch and rotate SSL certificates without maintaining static credentials.
- **Comprehensive Diagnostic Logging**: Streams Access Logs, Firewall Logs, and Performance Metrics to Log Analytics for centralized security auditing and SIEM (e.g., Microsoft Sentinel) monitoring.

## Application Gateway WAF Architecture

```
Internet Clients / Attackers
           │
           │ Ingress Traffic (HTTP:80 / HTTPS:443)
           ▼
[ Standard Public IP (pip-agw) ]
           │
           ▼
[ Application Gateway WAF v2 (agw-*) ]
   ├─ User-Assigned Identity (Key Vault TLS retrieval)
   ├─ Frontend Listeners (Port 80 / Port 443)
   ├─ OWASP 3.2 WAF Engine (Prevention Mode)
   │     ├─ SQL Injection Protection
   │     ├─ Cross-Site Scripting (XSS)
   │     ├─ Remote Command Execution (RCE)
   │     └─ Protocol Violations
   └─ Routing Rules ──► Backend Pool (default-backend)
           │                                 │
           │ Logs & Metrics                  │ Forwarded Clean Traffic (HTTPS:443)
           ▼                                 ▼
[ Log Analytics Workspace ]        [ Backend Workloads (App Service / VMs / AKS) ]
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
