# SQL Database - CAF Security Pillar Assessment

**Date**: 2026-05-07  
**Component**: SQL Database Module (Bicep)  
**CAF Pillar**: Security  
**Status**: ⚠️ Partial Compliance - 4/8 checks passed

---

## Checklist Results

### ✅ Compliant
- [x] TLS 1.2 minimum enforced
- [x] Firewall configured (Azure Services access)
- [x] Azure AD authentication capable (SQL Server supports it)
- [x] Tagging strategy applied

### ❌ Not Implemented
- [ ] **Auditing enabled** - No audit logging configured
- [ ] **Advanced Threat Detection** - Not enabled
- [ ] **Encryption at-rest (explicit)** - Default enabled but not explicitly configured
- [ ] **Backup strategy** - No backup retention/geo-replication documented
- [ ] **Access control** - No private endpoint configuration
- [ ] **Network isolation** - Firewall allows Azure Services (too permissive)
- [ ] **Managed identity authentication** - Connection strings only (no MSI-based auth)
- [ ] **Diagnostic logging** - No diagnostic settings to Log Analytics

---

## Gaps Analysis

### Critical Issues (High Priority)
1. **No Auditing/Logging** - Cannot detect unauthorized access or compliance violations
2. **No Advanced Threat Detection** - Attacks go undetected
3. **No Diagnostic Logging** - Database activities not traceable
4. **Firewall Too Permissive** - "Allow Azure Services" opens to all Azure tenants
5. **No Network Isolation** - Should use private endpoints only

### Important Issues (Medium Priority)
6. **No Backup Geo-Replication** - Single region failure = data loss
7. **No Access Key Rotation** - Manual SA password management
8. **Implicit Encryption** - Should be explicit for compliance proof

### Design Issues (Low Priority)
9. **Connection String Model** - Should use managed identity instead
10. **No Data Masking** - Sensitive columns exposed

---

## Current Implementation Issues

The Bicep module creates a basic SQL Database with:
- ✅ Collation configured
- ✅ TLS 1.2 enforced
- ✅ Zone redundancy option
- ❌ **No security features beyond basic encryption**

```bicep
// Current code - MINIMAL SECURITY
resource sqlDatabase 'Microsoft.Sql/servers/databases@2021-02-01' = {
  parent: sqlServer
  name: databaseName
  location: location
  sku: {
    name: databaseSku
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: databaseMaxSizeGB * 1024 * 1024 * 1024
    zoneRedundant: databaseZoneRedundant
    // Missing: auditing, threat detection, encryption settings
  }
}
```

---

## CAF Security Framework Alignment

**Domain**: Security & Compliance  
**Required Standards**:
- ❌ Encryption enabled (implicit, not explicit)
- ❌ Network access restricted (NEEDS FIX - too permissive)
- ❌ Audit logging enabled (MISSING)
- ❌ Access control configured (NEEDS FIX)
- ❌ Threat detection enabled (MISSING)

---

## Recommended Code Changes

### 1. Enable SQL Server Auditing

```bicep
param storageAccountId string
param storageAccountKey string

// SQL Server Auditing Policy
resource sqlServerAuditingPolicy 'Microsoft.Sql/servers/auditingSettings@2023-05-01-preview' = {
  parent: sqlServer
  name: 'Default'
  properties: {
    state: 'Enabled'
    storageEndpoint: 'https://${storageAccountName}.blob.core.windows.net'
    storageAccountAccessKey: storageAccountKey
    retentionDays: 90
    auditActionsAndGroups: [
      'SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP'
      'FAILED_DATABASE_AUTHENTICATION_GROUP'
      'BATCH_COMPLETED_GROUP'
      'STATEMENT_COMPLETED_GROUP'
    ]
    isStorageSecondaryKeyInUse: false
    isAzureMonitorTargetEnabled: true
    queueDelayMs: 4000
  }
}
```

### 2. Enable Advanced Threat Detection

```bicep
resource sqlServerThreatDetection 'Microsoft.Sql/servers/securityAlertPolicies@2023-05-01-preview' = {
  parent: sqlServer
  name: 'Default'
  properties: {
    state: 'Enabled'
    disabledAlerts: [
      // Leave empty to enable all alerts
    ]
    emailAddresses: [
      'security-team@company.com'
    ]
    emailNotificationAdmins: true
    retentionDays: 30
  }
}
```

### 3. Configure Database-Level Auditing

```bicep
resource databaseAuditingPolicy 'Microsoft.Sql/servers/databases/auditingPolicies@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'Default'
  properties: {
    state: 'Enabled'
    storageEndpoint: 'https://${storageAccountName}.blob.core.windows.net'
    storageAccountAccessKey: storageAccountKey
    retentionDays: 90
    auditActionsAndGroups: [
      'SUCCESSFUL_SELECT'
      'FAILED_SELECT'
      'SUCCESSFUL_INSERT'
      'FAILED_INSERT'
      'SUCCESSFUL_UPDATE'
      'FAILED_UPDATE'
      'SUCCESSFUL_DELETE'
      'FAILED_DELETE'
    ]
  }
}
```

### 4. Enable Transparent Data Encryption (Explicit)

```bicep
resource tdeProtector 'Microsoft.Sql/servers/keys@2023-05-01-preview' = {
  parent: sqlServer
  name: 'myServerKey'
  properties: {
    serverKeyType: 'AzureKeyVault'  // Or 'ServiceManaged' for Azure-managed
    uri: '${keyVaultUri}keys/SQLTDEKey/version'
  }
}

resource databaseTde 'Microsoft.Sql/servers/databases/transparentDataEncryption@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'current'
  properties: {
    state: 'Enabled'
  }
}
```

### 5. Configure Private Endpoint

```bicep
param subnetId string
param keyVaultId string

// Private Endpoint for SQL Database
resource sqlPrivateEndpoint 'Microsoft.Network/privateEndpoints@2021-02-01' = {
  name: 'pe-${sqlServerName}'
  location: location
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'sql-connection'
        properties: {
          privateLinkServiceId: sqlServer.id
          groupIds: [
            'sqlServer'
          ]
        }
      }
    ]
  }
  tags: tags
}

// DNS Zone for private endpoint
resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'privatelink.database.windows.net'
  location: 'global'
  
  resource dnsLink 'virtualNetworkLinks@2020-06-01' = {
    name: 'sql-vnet-link'
    properties: {
      registrationEnabled: false
      virtualNetwork: {
        id: vnetId
      }
    }
  }
  
  resource dnsRecord 'A@2020-06-01' = {
    name: sqlServerName
    properties: {
      ttl: 10
      aRecords: [
        {
          ipv4Address: sqlPrivateEndpoint.properties.customDnsConfigs[0].ipAddresses[0]
        }
      ]
    }
  }
}
```

### 6. Configure Firewall Rules

```bicep
// Restrict to specific IP ranges instead of "Allow Azure Services"
resource sqlFirewallRuleVNet 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAppServiceVNet'
  properties: {
    startIpAddress: '10.0.2.0'      // App subnet only
    endIpAddress: '10.0.2.255'
  }
}

// Remove: AllowAzureServices (TOO PERMISSIVE)
// Instead, use Private Endpoints
```

### 7. Enable Diagnostic Logging

```bicep
param logAnalyticsWorkspaceId string

resource sqlDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${sqlServerName}-diagnostics'
  scope: sqlServer
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'SQLSecurityAuditEvents'
        enabled: true
      }
      {
        category: 'SQLInsights'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Basic'
        enabled: true
      }
    ]
  }
}

resource databaseDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${databaseName}-diagnostics'
  scope: sqlDatabase
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'Errors'
        enabled: true
      }
      {
        category: 'DatabaseWaitStatistics'
        enabled: true
      }
      {
        category: 'Timeouts'
        enabled: true
      }
    ]
  }
}
```

### 8. Backup Configuration

```bicep
// Long-term retention
resource backupLongTermRetention 'Microsoft.Sql/servers/databases/backupLongTermRetentionPolicies@2023-05-01-preview' = {
  parent: sqlDatabase
  name: 'default'
  properties: {
    weeklyRetention: 'PT4W'   // 4 weeks
    monthlyRetention: 'PT12M'  // 12 months
    yearlyRetention: 'PT7Y'    // 7 years
    weekOfYear: 1
  }
}

// Geo-replication for disaster recovery
param secondaryRegion string

resource sqlDatabaseGeoReplica 'Microsoft.Sql/servers/databases/replicationLinks@2021-02-01' = {
  parent: sqlDatabase
  name: 'replica-link'
  properties: {
    replicationMode: 'sync'
    partnerServer: secondaryServer.name
    partnerDatabase: databaseName
    partnerResourceGroupName: secondaryResourceGroup
  }
}
```

### 9. Managed Identity Authentication

```bicep
// Enable managed identity on App Service
param appServiceIdentityId string

// Grant SQL permissions to App Service managed identity
resource sqlDatabaseUser 'Microsoft.Sql/servers/databases/users@2021-02-01' = {
  parent: sqlDatabase
  name: appServiceName
  properties: {
    principalType: 'Application'
    externalLoginName: appServiceIdentityId
    externalPrincipalId: appSe