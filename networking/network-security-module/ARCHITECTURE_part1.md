# Network Security Module - Architecture & CAF Alignment

The [Bicep entry point](bicep/main.bicep) deploys a VNet with four tier-specific subnets and NSGs. The [sample](bicep/parameters.json) leaves legacy NSG flow logging disabled. Azure stopped accepting new NSG flow logs after June 30, 2025. The existing-resource option requires a matching regional Network Watcher, storage account and workspace. [Microsoft retirement guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

**Purpose**: Reusable, CAF-compliant networking module providing enterprise-grade network segmentation, security, and monitoring.

**Status**: ✅ CAF Operational Excellence Aligned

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

#### Web Tier NSG

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| Internet | Inbound | 443 | Web Subnet | Allow | HTTPS traffic |
| Internet | Inbound | 80 | Web Subnet | Allow | HTTP redirect |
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
| App | Outbound | 443 | AzureCloud | Allow | Key Vault/Storage |
| App | Outbound | 443 | AzureMonitor | Allow | Diagnostics |

#### Data Tier NSG (Most Restrictive)

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| App Subnet | Inbound | 1433 | Data Subnet | Allow | SQL access |
| App Subnet | Inbound | 443 | Data Subnet | Allow | Cosmos DB |
| Any | Inbound | * | Any | Deny | Default deny (strict isolation) |
| Data | Outbound | 443 | AzureMonitor | Allow | Diagnostics only |

#### Management Subnet NSG

| Source | Direction | Port | Destination | Action | Purpose |
|--------|-----------|------|-------------|--------|----------|
| Admin IP | Inbound | 3389 | Mgmt Subnet | Allow | RDP from admin IP |
| Any | Inbound | * | Any | Deny | Default deny |
| Mgmt | Outbound | 443 | AzureCloud | Allow | Azure services |

---

## Service Endpoints

Service endpoints enable private connectivity to Azure services without traversing the public internet.

**Enabled For**:
- `Microsoft.Storage` - Web, App, Data subnets
- `Microsoft.Sql` - App, Data subnets
- `Microsoft.KeyVault` - Web, App, Data, Mgmt subnets
- `Microsoft.ServiceBus` - Web, App subnets
- `Microsoft.EventHub` - Web, App subnets

**Configuration**: Parameterized via `enableServiceEndpoints` (default: true)

---

## Diagnostics & Monitoring

### NSG Diagnostics

Each NSG has diagnostic settings configured:

**Logs Collected**:
- `NetworkSecurityGroupEvent` - Security rule evaluations
- `NetworkSecurityGroupRuleCounter` - Rule hit counts

**Destination**: Log Analytics workspace (specified via `logAnalyticsWorkspaceId`)

### NSG Flow Logs

Network flow logs capture traffic patterns for security analysis and troubleshooting.

**Enabled For**: Web and Data subnets (configurable)

**Configuration**:
- Storage: Stored in blob storage (specify via `flowLogsStorageAccountId`)
- Analytics: Processed in Log Analytics for Traffic Analytics
- Retention: Configurable (default: 90 days)
- Interval: 10-minute processing window

**Queries Available**:
```kusto
// Top blocked flows
AzureNetworkAnalytics_CL
| where flowType_s == "MaliciousFlow"
| summarize Count = count() by SourceIP, DestinationIP, DestinationPort
| top 10 by Count

// Policy rule hits
AzureNetworkAnalytics_CL
| where allExtractedFields_s contains "DenyRDP"
| summarize RuleHits = count(), SourceIPs = dcount(SourceIP) by bin(TimeGenerated, 1h)
```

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
| `managementSourceIp` | string | empty | Allowed source IP for RDP |

### Monitoring

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enableFlowLogs` | bool | false | Manage existing NSG flow logs |
| `flowLogsStorageAccountId` | string | required | Storage account for logs |
| `logAnalyticsWorkspaceId` | string | required | Log Analytics workspace ID |
| `flowLogsRetentionDays` | int | 90 | Flow log retention (30-365) |

---

## Deployment

### Prerequisites

1. **Resource Group**: Deployment target
2. **Storage Account**: For NSG flow logs (with appropriate permissions)
3. **Log Analytics Workspace**: For diagnostics and analytics
4. **Network Watcher**: Must exist in the region (created automatically by Azure)

### Deploy via CLI

```bash
# Validate template
az deployment group validate \
  --resource-group rg-network \
  --template-file main.bicep \
  --parameters parameters.json

# Deploy
az deployment group create \
  --resource-group rg-network \
  --template-file main.bicep \
  --parameters parameters.json
```

### Deploy via PowerShell

```powershell
# Validate
Test-AzResourceGroupDeployment `
  -ResourceGroupName rg-network `
  -TemplateFile main.bicep `
  -TemplateParameterFile parameters.json

# Deploy
New-AzResourceGroupDeployment `
  -ResourceGroupName rg-network `
  -TemplateFile main.bicep `
  -TemplateParameterFile parameters.json
```

---

## Usage in Reference Architectures

### Import Module

```bicep
module network 'br:registry.azure.com/network-security-module:1.0' = {
  name: 'networkDeployment'
  params: {
    location: location
    vnetName: 'vnet-app-${environment}'
    workloadName: 'app'
    environment: environment
    logAnalyticsWorkspaceId: logAnalytics.id
    flowLogsStorageAccountId: storageAccount.id
    tags: tags
  }
}
```

### Access Subnet IDs

```bicep
// In your resource definitions
resource appService 'Microsoft.Web/sites@2023-01-01' = {
  properties: {
    virtualNetworkSubnetId: network.outputs.webSubnetId
    // ...
  }
}

resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  properties: {
    vnetRouteAllEnabled: true
    // ...
  }
}
```

---

## CAF Compliance Checklist

✅ **Naming Conventions**
- Resource names follow CAF pattern: `<type>-<workload>-<tier>-<environment>`
- Example: `nsg-app-web-prod`

✅ **Security Baseline**
- Network segmentation by tier (web, app, data, management)
- NSGs with least privilege rules
- Managed identities for access control
- Service endpoints for PaaS services
- Diagnostic logging to Log Analytics

✅ **Operational Excellence**
- IaC with Bicep (no manual configuration)
- NSG flow logs for monitoring
- Network Watcher integration
- Comprehensive tagging strategy
- Documentation of network architecture

✅ **Reliability**