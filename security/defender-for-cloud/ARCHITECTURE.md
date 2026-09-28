# Architecture Decision Record — Azure Policy + Defender for Cloud

## Status
Accepted

## Context
Security posture management requires both proactive policy enforcement (Azure Policy) and reactive threat detection (Defender for Cloud). These are subscription-level concerns, not workload-level concerns.

## Decision
Enable Defender for Cloud Standard tier for six resource types (VMs, SQL, Storage, Containers, Key Vaults, ARM). Assign the Azure Security Benchmark initiative. Configure a security contact for alert notifications.

## Key Design Decisions

### 1. Six Defender Plans
The six plans cover the most common Azure resource types. Each plan has independent pricing:
- VMs: ~$15/server/month
- Containers: ~$7/vCore/month
- Others: see Azure pricing calculator

Plans are additive — enable only what is deployed to minimize cost.

### 2. Azure Security Benchmark Initiative
The ASB initiative (`1f3afdf9-d0c9-4c3d-847f-89da613e70a8`) maps to CIS Azure 1.4, NIST SP 800-53, and other frameworks. Assign at subscription scope to cover all resource groups.

### 3. Log Analytics for Security Events
Security Center is configured to send all agent data to the dedicated Log Analytics workspace (`law-dfc-<env>-security`) with 90-day retention. This provides a centralized audit trail.

### 4. Subscription Scope for Bicep
The Bicep `main.bicep` uses `targetScope = 'subscription'` to create the resource group and delegate to a module at resource group scope. This is required for subscription-level Defender and Policy resources.

### 5. Tag Policy at Subscription Level
The `96670d01-0a4d-4649-9c89-2d3abc0a5025` policy requires the `Environment` tag on all resource groups. This enforces CAF tagging governance without custom policy authoring.

## Consequences
- **Positive**: Unified security posture view across all workloads
- **Positive**: Automated policy compliance scoring and remediation tasks
- **Negative**: Defender plans add per-resource cost — review coverage vs. budget
- **Trade-off**: Policy assignments are subscription-scoped — IaC requires subscription-level permissions

## References
- [Defender for Cloud overview](https://learn.microsoft.com/azure/defender-for-cloud/defender-for-cloud-introduction)
- [Azure Security Benchmark](https://learn.microsoft.com/azure/defender-for-cloud/concept-regulatory-compliance)
- [Azure Policy at scale](https://learn.microsoft.com/azure/governance/policy/overview)
