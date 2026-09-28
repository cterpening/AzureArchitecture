# Architecture Decision Record — Azure Arc-Enabled SQL Server

## Status
Accepted

## Context
Organizations with on-premises SQL Server workloads need Azure-native management capabilities (patching, assessment, Defender for SQL, policy compliance) without migrating data to Azure.

## Decision
Deploy the Azure control plane for Arc-enabled SQL Server. The actual SQL Server instances reside on-premises and are onboarded via the Azure Connected Machine agent. IaC manages only the Azure-side resources.

## Key Design Decisions

### 1. Log Analytics as Assessment Hub
SQL best practices assessment results are ingested into Log Analytics, enabling centralized querying across all Arc-connected SQL instances.

### 2. Key Vault with RBAC Authorization
Key Vault uses RBAC (`enableRbacAuthorization: true`) instead of access policies. This aligns with CAF guidance and simplifies permission management for the Arc agent service principal.

### 3. Assessment Storage (Private)
Blob storage container is private. Access requires managed identity + role assignment — no public URLs for assessment data.

### 4. Policy Assignment
The `f91991d1-5383-4c95-8ee5-5ac423dd8bb1` built-in policy deploys the SQL best practices assessment extension to Arc-enabled SQL servers automatically.

## Consequences
- **Positive**: Unified policy and compliance view across on-premises SQL instances
- **Positive**: Defender for SQL threat protection without cloud migration
- **Negative**: Arc agent must be installed on each on-premises machine (post-deploy step)
- **Trade-off**: IaC cannot fully automate Arc registration — agent installation remains a manual or scripted step on the source machine

## References
- [Azure Arc-enabled SQL Server overview](https://learn.microsoft.com/azure/azure-arc/data/managed-instance-overview)
- [SQL best practices assessment](https://learn.microsoft.com/sql/sql-server/azure-arc/assess)
- [Defender for SQL on Arc](https://learn.microsoft.com/azure/defender-for-cloud/defender-for-sql-usage)
