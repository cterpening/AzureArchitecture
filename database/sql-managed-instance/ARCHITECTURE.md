# Architecture Decision Record — Azure SQL Managed Instance

## Status
Implemented

## Key Decisions

### AD-001: Dedicated Subnet with Delegation
SQL MI requires exclusive delegation to `Microsoft.Sql/managedInstances` with specific NSG and route table requirements.

### AD-002: No Public Endpoint
`publicDataEndpointEnabled = false` — access only via private VNet or VNet peering.

### AD-003: LicenseIncluded
Default LicenseIncluded pricing. Use AzureHybridBenefit for organisations with SQL Server SA licences.

### Note: Pattern Fit
SQL MI requires dedicated infrastructure (4–6h provisioning) and significant cost. Not suitable for dev/test-only workloads — consider Azure SQL Database Serverless instead.

## References
- [SQL MI architecture](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/connectivity-architecture-overview)

---
*Made with IBM Bob — Azure Architecture Accelerator*
