# Architecture — Azure Well-Architected Governance

## Overview

The Azure Well-Architected Framework (WAF) defines five pillars: Reliability, Security, Cost Optimization, Operational Excellence, and Performance Efficiency. This pattern provisions the observability infrastructure to continuously assess workloads against WAF best practices and route actionable findings to the right teams.

## Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-waf-governance-dev                           │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Log Analytics: log-waf-governance-dev (90-day retention)  │  │
│  │                                                            │  │
│  │  Data Sources:                                             │  │
│  │  ┌───────────────┐  ┌───────────────┐  ┌──────────────┐   │  │
│  │  │ Azure Advisor │  │ Security Ctr  │  │ Diagnostic   │   │  │
│  │  │ Recommendations│  │ (Defender)    │  │ Settings     │   │  │
│  │  └───────────────┘  └───────────────┘  └──────────────┘   │  │
│  │                                                            │  │
│  │  Workbooks (WAF assessment dashboard)                      │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Monitor Action Group: ag-waf-dev                                │
│  [Email / SMS / Webhook → PagerDuty / Teams]                     │
└──────────────────────────────────────────────────────────────────┘
                │ Alert rules on WAF findings
                ▼
          Engineering Teams
```

## WAF Pillars and Tooling

| Pillar | Azure Tools |
|---|---|
| Reliability | Azure Advisor (HA recommendations), Service Health |
| Security | Microsoft Defender for Cloud, Azure Policy |
| Cost Optimization | Azure Cost Management, Advisor cost recommendations |
| Operational Excellence | Azure Monitor, Log Analytics, Application Insights |
| Performance Efficiency | Azure Monitor metrics, Load Testing results |

## Assessment Workflow

```
1. Run Azure Advisor WAF assessment (Portal or CLI)
       ↓
2. Findings exported to Log Analytics workspace
       ↓
3. Alert rules fire on critical/high findings → Action Group
       ↓
4. Teams review in WAF Workbook dashboard
       ↓
5. Engineers create backlog items for remediation
       ↓
6. Re-assessment validates improvement
```

## Azure Policy Integration

- Management Group policy assignments enforce CAF mandatory tags, allowed SKUs, and regional restrictions
- `Deny` effects block non-compliant resource creation
- Compliance reports visible in Log Analytics via Policy `InsightsMetrics`

## Security Controls

| Control | Implementation |
|---|---|
| Data retention | 90-day Log Analytics retention |
| Access | Azure RBAC on Log Analytics workspace |
| Alerting | Monitor Action Group with email/webhook |
| Policy enforcement | Management Group policy assignments (per environment) |

## References

- [Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/)
- [WAF assessment tool](https://learn.microsoft.com/en-us/azure/well-architected/assessments)
- [Azure Advisor WAF integration](https://learn.microsoft.com/en-us/azure/advisor/advisor-well-architected-review)
