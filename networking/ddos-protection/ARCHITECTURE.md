# Architecture — Azure DDoS Protection Standard

## Design Decisions

- **Standard tier** over Basic — provides adaptive tuning, telemetry, SLA guarantee, and rapid response team
- **Shared plan model** — one plan covers multiple VNets, cost is amortized across workloads
- **Standard Public IP** required — DDoS protection does not apply to Basic SKU IPs
- **Metric alert on IfUnderDDoSAttack** — immediate notification without relying on polling

## Protection Scope

DDoS Protection Standard automatically mitigates:
- **Volumetric attacks** — flood bandwidth with garbage traffic
- **Protocol attacks** — exploit weaknesses in TCP/UDP/ICMP state
- **Resource layer attacks** — application-level (Layer 7) — combine with WAF

## Alert Flow

```
DDoS Attack Detected
       │
       ▼ metric > 0
IfUnderDDoSAttack (pip-web)
       │
       ▼ alert fires
Monitor Metric Alert
       │
       ▼
Action Group → Email (ops-team@...)
```

## Diagnostic Categories

| Log Category | Description |
|---|---|
| DDoSProtectionNotifications | When attack starts/ends |
| DDoSMitigationFlowLogs | Per-flow mitigation records |
| DDoSMitigationReports | Post-attack summary |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
