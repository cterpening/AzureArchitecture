# Network Security Module - Architecture & CAF Alignment

The [Terraform module](README.md) and [Bicep entry point](bicep/main.bicep) each deploy a VNet with four tier-specific subnets and NSGs. The [sample](bicep/parameters.json) leaves legacy NSG flow logging disabled. Azure stopped accepting new NSG flow logs after June 30, 2025. The existing-resource option requires a matching regional Network Watcher, storage account and workspace. [Microsoft retirement guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

**Purpose**: Reusable, CAF-compliant networking module providing enterprise-grade network segmentation, security, and monitoring.

**Target Architectures**: All reference implementations (web, compute, data, integration, DevOps)

---

## Overview

This module implements Azure best practices and Cloud Adoption Framework (CAF) guidance for:

- **Network Segmentation**: 4-tier architecture (web, app, data, management)
- **Security**: Network Security Groups with principle of least privilege
- **Compliance**: Diagnostic logging, flow logs, and Azure Monitor integration
- **PaaS Integration**: Service endpoints and private endpoint support
- **Management**: Optional DDoS protection, custom DNS, network monitoring

---

## Architecture

### Network Layout

```
VNet (10.0.0.0/16)
├── Web Subnet (10.0.1.0/24) [NSG: Allow HTTP/HTTPS]
│   ├─→ Application tier (port 443)
│   └─→ Key Vault (service endpoint)
├── App Subnet (10.0.2.0/24) [NSG: Allow from web, to data]
│   ├─→ Data subnet (port 1433 - SQL)
│   ├─→ Key Vault (service endpoint)
│   └─→ Storage (service endpoint)
├── Data Subnet (10.0.3.0/24) [NSG: Allow from app only]
│   ├─→ SQL Database (port 1433)
│   ├─→ Cosmos DB (port 443)
│   └─→ Storage (service endpoint)
└── Management Subnet (10.0.4.0/24) [NSG: Restricted access]
    └─→ Bastion/Jump hosts (optional)
```

### Network Security Group Rules Matrix

The tables show explicit rules. Setting `allowInternetToWeb` to false changes the two public web rules to deny. Management RDP requires a configured source address. Azure's built-in rules also affect unmatched traffic. [Effective rules](ARCHITECTURE_part2.md)

#### Web Tier NSG

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| Internet | Inbound | 443 | Web Subnet | Allow | HTTPS traffic |
| Internet | Inbound | 80 | Web Subnet | Allow | HTTP (the application handles redirection) |
| Internet | Inbound | 3389 | Any | Deny | Block RDP |
| Internet | Inbound | 22 | Any | Deny | Block SSH |
| Web | Outbound | * | App Subnet | Allow | App tier communication |
| Web | Outbound | 443 | AzureCloud | Allow | Key Vault access |
| Web | Outbound | 443 | AzureMonitor | Allow | Logging & metrics |
| Web | Outbound | * | Internet | Deny | Default deny (whitelist only necessary) |

#### App Tier NSG

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| Web Subnet | Inbound | * | App Subnet | Allow | Accept web tier traffic |
| Mgmt Subnet | Inbound | * | App Subnet | Allow | Management access |
| Any | Inbound | * | Any | Deny | Default deny |
| App | Outbound | 1433 | Data Subnet | Allow | SQL Server (port 1433) |
| App | Outbound | 443 | AzureCloud | Allow | Azure services |
| App | Outbound | 443 | Storage | Allow | Storage access |
| App | Outbound | 443 | AzureMonitor | Allow | Diagnostics |

#### Data Tier NSG (Most Restrictive)

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| App Subnet | Inbound | 1433 | Data Subnet | Allow | SQL access |
| App Subnet | Inbound | 443 | Data Subnet | Allow | Cosmos DB |
| Any | Inbound | * | Any | Deny | Default deny (strict isolation) |
| Data | Outbound | 443 | AzureMonitor | Allow | Explicit Azure Monitor allow |

#### Management Subnet NSG

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| Admin IP | Inbound | 3389 | Mgmt Subnet | Allow | RDP from admin IP |
| Any | Inbound | * | Any | Deny | Default deny |
| Mgmt | Outbound | 443 | AzureCloud | Allow | Azure services |

---

## Service Endpoints

Service endpoints route traffic to supported services over the Azure backbone. Grant the subnet access in the destination service firewall where required.

**Enabled For**:
- `Microsoft.Storage` - Web, App, Data subnets
- `Microsoft.Sql` - App, Data subnets
- `Microsoft.KeyVault` - Web, App, Data, Mgmt subnets
- `Microsoft.ServiceBus` - Web, App subnets
- `Microsoft.EventHub` - Web subnet

**Configuration**: Parameterized via `enableServiceEndpoints` (default: true)

---

## Diagnostics & Monitoring

### NSG Diagnostics

Supply a workspace resource ID to export the following two log categories from each NSG.

**Logs Collected**:
- `NetworkSecurityGroupEvent` - Security rule evaluations
- `NetworkSecurityGroupRuleCounter` - Rule hit counts

**Destination**: Log Analytics workspace (specified via `logAnalyticsWorkspaceId`)

### NSG Flow Logs

Network flow logs capture traffic patterns for security analysis and troubleshooting.

**Existing exports**: Web and data NSGs, with explicit opt-in. For new collection, use VNet flow logs.

**Configuration**:
- Storage: Stored in blob storage (specify via `flowLogsStorageAccountId`)
- Analytics: Processed in Log Analytics for Traffic Analytics
- Retention: Configurable (default: 90 days)
- Interval: 10-minute processing window

[Workspace queries and preconditions](TESTING.md)

---

## Parameters

### Core Networking

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `location` | string | resourceGroup().location | Azure region |
| `vnetName` | string | required | Virtual Network name |
| `vnetAddressSpace` | string | 10.0.0.0/16 | VNet address space |
| `environment` | string | dev | Environment (dev/staging/prod) |
| `workloadName` | string | app | Workload/application name |

### Subnets

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `webSubnetPrefix` | string | 10.0.1.0/24 | Web tier subnet |
| `appSubnetPrefix` | string | 10.0.2.0/24 | Application tier subnet |
| `dataSubnetPrefix` | string | 10.0.3.0/24 | Data tier subnet |
| `managementSubnetPrefix` | string | 10.0.4.0/24 | Management subnet |

### Security

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enableDdosProtection` | bool | false | Enable DDoS Protection Standard |
| `ddosProtectionPlanId` | string | empty | DDoS plan resource ID |
| `enableServiceEndpoints` | bool | true | Enable service endpoints for PaaS |
| `allowInternetToWeb` | bool | true | Permit incoming Internet HTTP and HTTPS to the web tier |
| `managementSourceIp` | string | empty | Allowed source IP for RDP |

### Monitoring

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enableFlowLogs` | bool | false | Manage existing NSG flow logs |
| `flowLogsStorageAccountId` | string | empty | Storage account for logs |
| `logAnalyticsWorkspaceId` | string | empty | Log Analytics workspace ID |
| `flowLogsRetentionDays` | int | 90 | Flow log retention (30-365) |

---

## Deployment

Run from this starter directory. An existing resource group is sufficient for the sample. To export diagnostics, supply a workspace ID. To maintain existing legacy flow logs, Bicep also expects the watcher `NetworkWatcher_<location>` and its web/data flow logs in this resource group, plus the storage account and workspace. Terraform accepts the watcher name and resource group as inputs.

```sh
python bicep/tests/validate.py --bicep bicep
az deployment group what-if --resource-group rg-network --template-file bicep/main.bicep --parameters @bicep/parameters.json
```

After reviewing the preview, use `az deployment group create` with the same arguments to deploy. From a Bicep file stored beside this document, reference the checked-in module directly.

```bicep
param environment string = 'dev'
module network './bicep/main.bicep' = {
  name: 'networkDeployment'
  params: {
    vnetName: 'vnet-app-${environment}'
    workloadName: 'app'
    environment: environment
  }
}
output appSubnetId string = network.outputs.appSubnetId
```

The Terraform equivalent returns `subnet_ids` and `nsg_ids` keyed by tier. The network resources use the deploying principal's permissions. [Terraform setup and adoption](README.md) · [Effective rules and troubleshooting](ARCHITECTURE_part2.md)
