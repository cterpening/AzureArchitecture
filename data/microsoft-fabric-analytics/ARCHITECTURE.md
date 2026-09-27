# Architecture Decision Record — Microsoft Fabric Analytics Platform

## Status
Implemented (Bicep for Fabric capacity; Terraform for supporting infrastructure)

## Key Decisions

### AD-001: Bicep for Fabric Capacity
`Microsoft.Fabric/capacities` is available in Bicep but not in the `hashicorp/azurerm` v3 provider. Bicep is the primary deployment path for the Fabric capacity.

### AD-002: F2 Default SKU
F2 is the minimum Fabric capacity (2 Fabric Units). Suitable for dev/test. Production workloads should use F64+ for reasonable performance on large datasets.

### AD-003: ADLS Gen2 as OneLake Companion
OneLake is built on ADLS Gen2. A companion storage account provides a migration path and external table support for non-Fabric workloads.

### Pattern Note
Microsoft Fabric is a fully managed SaaS platform. Most configuration (workspaces, lakehouses, data pipelines) is done through the Fabric portal or REST API post-capacity provisioning.

## References
- [Microsoft Fabric overview](https://learn.microsoft.com/en-us/fabric/get-started/microsoft-fabric-overview)
- [Fabric capacities](https://learn.microsoft.com/en-us/fabric/admin/capacity-settings)

---
*Made with IBM Bob — Azure Architecture Accelerator*
