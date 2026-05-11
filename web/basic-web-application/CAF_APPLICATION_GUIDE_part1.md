# Basic Web Application - CAF Compliant Deployment Guide

**Status**: ✅ CAF Operational Excellence Aligned  
**Version**: 2.0 (Network Security Module Integrated)  
**Last Updated**: 2026-05-11

---

## Overview

This guide explains how the Basic Web Application now integrates the CAF-compliant Network Security Module to achieve enterprise-grade security, monitoring, and compliance.

### Key Improvements from v1.0 → v2.0

| Feature | v1.0 | v2.0 | Impact |
|---------|------|------|--------|
| Network Segmentation | None | 4-tier (web, app, data, mgmt) | 🔐 Reduced blast radius, security isolation |
| Network Security Groups | None | Comprehensive with least privilege | 🔐 CRITICAL gaps remediated |
| Diagnostics | Partial | Full (NSG, SQL, App Service, flow logs) | 📊 Complete observability |
| SQL Database Security | Basic | AAD auth + firewall + service endpoint | 🔐 Enhanced access control |
| App Service Isolation | None | VNet integration + subnet placement | 🔐 Network-level protection |
| Monitoring | App Insights only | Log Analytics + flow logs + diagnostics | 📊 Security and performance insights |

---

## Architecture

### Network Design

```
┌─────────────────────────────────────────────────────────────┐
│ VNet: 10.0.0.0/16                                          │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│ ┌──────────────────────────────────────────────────────┐   │
│ │ Web Tier (10.0.1.0/24)                               │   │
│ │ ├─ NSG: Allow HTTP/HTTPS inbound                    │   │
│ │ ├─ Blocks: RDP, SSH, direct data access            │   │
│ │ └─ Routes: AppService → App Tier (port 443)        │   │
│ └──────────────────────────────────────────────────────┘   │
│              ↓ (Service endpoint to KV, Storage)            │
│                                                              │
│ ┌──────────────────────────────────────────────────────┐   │
│ │ App Tier (10.0.2.0/24)                               │   │
│ │ ├─ NSG: Allow from web, mgmt tiers only            │   │
│ │ ├─ App Service deployed here (VNet integrated)      │   │
│ │ └─ Routes: App Service → Data Tier (port 1433 SQL) │   │
│ └──────────────────────────────────────────────────────┘   │
│              ↓ (Service endpoint to Storage, SQL, KV)       │
│                                                              │
│ ┌──────────────────────────────────────────────────────┐   │
│ │ Data Tier (10.0.3.0/24) [RESTRICTED]               │   │
│ │ ├─ NSG: Allow ONLY from App Tier (port 1433)       │   │
│ │ ├─ SQL Server firewall: Service endpoint only      │   │
│ │ └─ Deny: All other inbound/outbound               │   │
│ └──────────────────────────────────────────────────────┘   │
│                                                              │
│ ┌──────────────────────────────────────────────────────┐   │
│ │ Management Tier (10.0.4.0/24) [Restricted]         │   │
│ │ ├─ NSG: Allow RDP from authorized IP only          │   │
│ │ └─ Routes: Azure services only                     │   │
│ └──────────────────────────────────────────────────────┘   │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Resource Layout

```
Resource Group: rg-basicweb-prod-eastus

├─ Networking (Network Security Module)
│  ├─ vnet-basicweb-prod
│  ├─ nsg-basicweb-web-prod
│  ├─ nsg-basicweb-app-prod
│  ├─ nsg-basicweb-data-prod
│  └─ nsg-basicweb-mgmt-prod
│
├─ Compute
│  ├─ asp-basicweb-*** (App Service Plan - S1)
│  └─ app-basicweb-*** (App Service - VNet integrated)
│
├─ Database
│  ├─ sql-basicweb-*** (SQL Server - Firewall: Service Endpoint)
│  └─ AppDatabase (SQL Database - AAD auth enabled)
│
├─ Security
│  └─ kv-basicweb-*** (Key Vault - Soft delete + Purge protection)
│
├─ Monitoring
│  ├─ law-basicweb-*** (Log Analytics Workspace - 30 day retention)
│  ├─ ai-basicweb-*** (Application Insights - Connected to LAW)
│  └─ st*** (Storage - NSG flow logs)
│
└─ Outputs
   ├─ vnetId, webSubnetId, appSubnetId, dataSubnetId
   ├─ appServiceUrl, sqlServerFqdn
   └─ logAnalyticsWorkspaceId
```

---

## Deployment

### Prerequisites

```bash
# 1. Create Resource Group
az group create \
  --name rg-basicweb-prod-eastus \
  --location eastus

# 2. Get Azure AD user info for SQL Admin
az ad user show --id your-email@contoso.com --query id
```

### Deploy (Original - No Networking)

```bash
az deployment group create \
  --resource-group rg-basicweb-prod-eastus \
  --template-file main.bicep \
  --parameters parameters.json
```

### Deploy (New - CAF Compliant with Networking)

```bash
# Using CAF-compliant template with network security module
az deployment group create \
  --resource-group rg-basicweb-prod-eastus \
  --template-file main_updated.bicep \
  --parameters parameters_caf_compliant.json \
  --parameters sqlAdminPassword="YourSecurePassword@123" \
  --parameters sqlAadAdminObjectId="<Azure-AD-Object-ID>"
```

### Key Parameters

| Parameter | Value | Notes |
|-----------|-------|-------|
| `deploymentEnvironment` | prod | dev/staging/prod |
| `appServiceSku` | S1 | S1 = 1 core, 1.75GB (minimum for VNet integration) |
| `databaseSku` | S0 | S0 = 10 DTUs (sufficient for small apps) |
| `enableFlowLogs` | true | NSG flow logs for security monitoring |
| `managementSourceIp` | (your IP) | Allow admin access to mgmt subnet |

---

## Post-Deployment Configuration

### 1. Configure Storage Account for Flow Logs

```bash
# If using auto-created storage account, enable versioning
STORAGE_NAME=$(az storage account list -g rg-basicweb-prod-eastus --query '[0].name' -o tsv)

az storage account blob-service-properties update \
  --account-name $STORAGE_NAME \
  --enable-change-feed true \
  --enable-versioning true
```

### 2. Deploy SQL Database Schema

```bash
# Connect using Azure AD authentication
SERVER=$(az sql server show -g rg-basicweb-prod-eastus -n sql-basicweb-*** --query fullyQualifiedDomainName -o tsv)

# Use sqlcmd or SQL Server Management Studio with AAD auth
sqlcmd -S $SERVER -d AppDatabase -U your-email@contoso.com -A
```

### 3. Configure Application Key Vault Reference

In your app code, reference secrets from Key Vault:

```csharp
// .NET example
var kvUri = new Uri(Environment.GetEnvironmentVariable("KeyVaultUri"));
var credential = new DefaultAzureCredential();
var client = new SecretClient(kvUri, credential);

var connectionString = (await client.GetSecretAsync("SqlConnectionString")).Value.Value;
```

### 4. Enable Application Service VNet Integration

```bash
# Verify VNet integration is configured
az webapp show -g rg-basicweb-prod-eastus -n app-basicweb-*** --query virtualNetworkSubnetId
```

---

## Monitoring & Observability

### View NSG Flow Logs

```kusto
// Log Analytics Query: Top denied flows
AzureNetworkAnalytics_CL
| where TimeGenerated > ago(24h)
| where FlowStatus_s == "D" // Denied
| summarize Count = count(), 
            SourceIPs = dcount(SourceIP),
            DestPorts = dcount(DestinationPort)
          by DestinationPort, ResourceGroup_s
| sort by Count desc
```

### Monitor Database Access

```kusto
// SQL Database audit logs
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where Category in ("Errors", "Deadlocks", "Timeouts")
| summarize ErrorCount = count() by ErrorMessage_s, bin(TimeGenerated, 1h)
```

### App Service Performance

```kusto
// Application Performance Monitoring
appRequests
| where timestamp > ago(24h)
| summarize 
    AvgDuration = avg(duration),
    P95Duration = percentile(duration, 95),
    FailureRate = (todouble(sum(toint(failed))) / count()) * 100
    by resultCode, name
```

---

## Security Best Practices

### 1. Database Access Control

✅ **Enabled**:
- Azure AD authentication (AAD-only optional)
- Service endpoint firewall
- SSL/TLS 1.2+ enforcement
- Audit logging
- Threat detection (optional)

❌ **Disabled**:
- SQL authentication (use AAD only)
- Open firewall (0.0.0.0/0)
- Unencrypted connections

### 2. Network Isolation

✅ **Enforced**:
- Data subnet: Only accessible from app tier
- App tier: Only accessible from web tier + management
- Web tier: HTTP/HTTPS inbound only
- No direct internet egress from data tier

### 3. Secrets Management

✅ **Implemented**:
- Key Vault for SQL connection strings
- Managed identity for app service access
- Soft delete + purge protection
- Diagnostic logging

### 4. Audit & Compliance

✅ **Tracking**:
- SQL Server audit logs (SecurityEvents)
- App Service HTTP request logs
- NSG flow logs (traffic patterns)
- Diagnostic logs (all resources)

---

## Troubleshooting

### App Service Can't Connect to Database

```bash
# 1. Verify VNet integration
az webapp show -g rg-basicweb-prod-eastus -n app-basicweb-*** \
  --query virtualNetworkSubnetId

# 2. Check SQL firewall - should show service endpoint rule
az sql server firewall-rule list -g rg-basicweb-prod-eastus \
  -s sql-basicweb-***
