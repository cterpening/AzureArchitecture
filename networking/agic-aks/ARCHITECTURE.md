# Architecture — Azure Application Gateway Ingress Controller (AGIC)

## Pattern #162

## Overview
AGIC is an AKS add-on that acts as a Kubernetes controller. It watches Ingress resources and translates them into Application Gateway routing rules, providing WAF, SSL termination, and L7 load balancing without managing a separate ingress controller.

## Component Diagram
```
Internet → [ App Gateway WAF_v2 ] → [ AKS (Azure CNI) ]
                                          │
                                   AGIC Controller
                                  (watches Ingress)
                                          │
                              Kubernetes Services + Pods
```

## Key Design Decisions
- **AGIC add-on** (managed) vs. Helm chart (self-managed) — add-on is preferred for simplicity
- **WAF_v2** provides OWASP protection at the gateway level
- **Azure CNI** required for AGIC; kubenet is not supported
- **Detection mode** initially — switch to Prevention after WAF tuning

## Security Controls
- WAF OWASP 3.2 rule set protects against OWASP Top 10
- System-assigned AKS identity manages App Gateway via RBAC
- HTTPS termination at App Gateway (configure cert separately)

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
