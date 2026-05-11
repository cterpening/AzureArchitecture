# Key Vault - CAF Security Pillar Assessment

**Date**: 2026-05-11  
**Component**: Azure Key Vault (Secrets Management)  
**CAF Pillar**: Security  
**Status**: 🟡 Partial Compliance - 4/10 checks passed

---

## Executive Summary

Key Vault is used across reference architectures for secrets management (SQL credentials, API keys, connection strings). Current implementations are **not production-ready** and require remediation in:

- 🔴 **CRITICAL**: Purge protection not enabled (unrecoverable deletion risk)
- 🔴 **CRITICAL**: No network ACLs (accessible from internet)
- 🔴 **CRITICAL**: No diagnostics/audit logging
- 🟡 **IMPORTANT**: No secret rotation policies
- 🟡 **IMPORTANT**: No backup/disaster recovery procedures
- 🟡 **IMPORTANT**: RBAC not optimized (over-permissive)

---

## Checklist Results

### ✅ Compliant
- [x] Key Vault created with appropriate SKU (Standard)
- [x] Soft delete enabled (7-day retention)
- [x] TLS 1.2 enforced (implicit)
- [x] Managed identity RBAC for access (in v2.0 templates)

### ❌ Not Implemented
- [ ] Purge protection enabled (CRITICAL)
- [ ] Network ACLs configured (CRITICAL)
- [ ] Diagnostic logging to Log Analytics (CRITICAL)
- [ ] Audit logging enabled
- [ ] Secret rotation policies
- [ ] Backup and recovery procedures documented
- [ ] Private endpoints for network isolation
- [ ] Key rotation schedule
- [ ] Access review process
- [ ] Naming standards applied consistently

---

## CAF Security Framework Alignment

**CAF Security Pillar Requirements**:

| Requirement | Current | Status | Priority |
|---|---|---|---|
| Encryption in transit | TLS 1.2 | ✅ Pass | - |
| Encryption at rest | Platform-managed | ✅ Pass | - |
| Access control (RBAC) | Managed identity + policies | ⚠️ Partial | HIGH |
| Network isolation | None | ❌ Fail | CRITICAL |
| Audit logging | None | ❌ Fail | CRITICAL |
| Key/Secret rotation | None | ❌ Fail | HIGH |
| Disaster recovery | None | ❌ Fail | HIGH |
| Compliance/Retention | Soft delete only | ⚠️ Partial | MEDIUM |

---

## Critical Findings

### 1. Purge Protection Not Enabled

**Current Code** (basic-web-application/main.bicep):
```bicep
enablePurgeProtection: false  // ← CRITICAL GAP
```

**Risk**: 
- User can permanently delete Key Vault and all secrets in 7 days (soft delete window)
- No recovery possible after purge protection window closes
- Violates CAF security baseline for production workloads

**Impact**: Accidental deletion = application outage, data loss

**Remediation**:
```bicep
enablePurgeProtection: true  // Force 90-day protection
```

---

### 2. No Network Isolation (Internet Accessible)

**Current Code**:
```bicep
properties: {
  // Missing: networkAcls
  accessPolicies: []  // No network restrictions
}
```

**Risk**:
- Key Vault is accessible from public internet by default
- Anyone with a valid credential can access secrets
- No layer-2 network segmentation

**Attack Surface**:
- Internet scanning tools can discover the vault
- Brute force attacks possible on managed identities
- Data exfiltration via internet egress

**Remediation** (add network ACLs):
```bicep
networkAcls: {
  defaultAction: 'Deny'       // Deny by default
  bypass: 'AzureServices'     // Allow Azure services
  virtualNetworkRules: [
    {
      id: '${vnet.id}/subnets/app-subnet'
    }
  ]
  ipRules: []  // No public IPs
}
```

---

### 3. No Diagnostic Logging

**Current State**: Zero audit trail

**Missing**:
- No Key Vault access logs
- No secret read/write audit trail
- No failed access attempts tracked
- No change history for RBAC policies

**Compliance Gap**:
- Fails audit requirements (HIPAA, PCI-DSS, SOC2)
- Cannot detect unauthorized access
- Cannot investigate security incidents

**Remediation** (add diagnostics):
```bicep
resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${keyVaultName}-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AuditEvent'        // Track secret access
        enabled: true
        retentionPolicy: { enabled: true, days: 365 }
      }
    ]
  }
}
```

---

### 4. No Secret Rotation Policy

**Current State**: Secrets stored indefinitely with no rotation

**Risks**:
- Compromised credentials never replaced
- Long-lived secrets increase exposure window
- SQL passwords, API keys never rotated
- Violates least-privilege and defense-in-depth

**Best Practice** (Microsoft Recommendation):
- **SQL Passwords**: Rotate every 90 days
- **API Keys**: Rotate every 180 days
- **Connection Strings**: Rotate on compromise or quarterly

**Remediation** (use Key Vault Rotation feature):
```bicep
resource secretRotation 'Microsoft.KeyVault/vaults/secrets@2023-02-01' = {
  parent: keyVault
  name: 'SqlConnectionString'
  properties: {
    value: connectionString
    attributes: {
      expires: dateTimeToEpoch(addDays(utcNow(), 90))  // 90-day TTL
    }
    contentType: 'sql-connection-string'
  }
}
```

---

### 5. Insufficient RBAC Configuration

**Current Gap**: Access policies too permissive

**Common Issue**:
```bicep
accessPolicies: [
  {
    objectId: appService.identity.principalId
    permissions: {
      secrets: ['get', 'list']  // Both get AND list - overly broad
    }
  }
]
```

**Risk**: 
- `list` permission allows enumerating all secrets
- Should only grant `get` for specific secret
- Violates least-privilege principle

**Remediation** (use RBAC instead):
```bicep
resource kvRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: keyVault
  name: guid(keyVault.id, appService.identity.principalId, 'KeyVaultSecretsUser')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')  // Secrets User
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
  }
}
```

---

### 6. No Private Endpoints

**Current State**: Public internet access only

**Risk**: 
- Traffic leaves VNet, traverses public internet
- Possible man-in-the-middle attacks
- No encryption tunnel to Key Vault

**Remediation** (add private endpoint):
```bicep
resource kvPrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = {
  name: 'pe-keyvault'
  location: location
  properties: {
    subnet: {
      id: '${vnet.id}/subnets/data-subnet'
    }
    privateLinkServiceConnections: [
      {
        name: 'kv-connection'
        properties: {
          privateLinkServiceId: keyVault.id
          groupIds: ['vault']
        }
      }
    ]
  }
}
```

---

## Gaps Analysis by Severity

### 🔴 CRITICAL (Fix Immediately)
1. **Purge Protection Disabled** - Risk of permanent secret deletion
2. **No Network ACLs** - Publicly accessible secrets management
3. **No Audit Logging** - Zero compliance trail, incident investigation impossible

### 🟡 IMPORTANT (Fix Before Production)
4. **No Secret Rotation** - Compromised credentials never replaced
5. **Overly Permissive RBAC** - Violates least-privilege principle
6. **No Private Endpoints** - Secrets traversing public internet

### 🟢 NICE-TO-HAVE (Roadmap)
7. Backup/recovery procedures
8. Automated compliance scanning
9. Advanced threat protection
10. Custom RBAC roles

---

## Recommended Code Changes

### 1. Enhanced Key Vault Configuration

```bicep
param location string
param keyVaultName string
param environment string
param tags object = {}
param logAnalyticsWorkspaceId string = ''
param enableNetworkRestriction bool = true
param allowedSubnetId string = ''

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: union(tags, { CAFCompliant: 'true' })
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: environment == 'prod' ? 'premium' : 'standard'
    }
    
    // Security: Protection from accidental deletion
    enableSoftDelete: true
    softDeleteRetentionInDays: 90  // Increased from 7
    enablePurgeProtection: true    // ← CRITICAL FIX
    
    // Security: Network isolation
    networkAcls: enableNetworkRestriction ? {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      virtualNetworkRules: !empty(allowedSubnetId) ? [
        {
          id: allowedSubnetId
        }
      ] : []
      ipRules: []
    } : {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
    
    // Security: Enable for public IP scenarios
    enableRbacAuthorization: true  // Use RBAC instead of access policies
    accessPolicies: []              // No legacy access policies
    
    // Encryption: Always use platform encryption
    enabledForDeployment: false     // Don't allow VMs to retrieve secrets
    enabledForDiskEncryption: false // Don't use for disk encryption
    enabledForTemplateDeployment: false
  }
}

// ============================================================================
// DIAGNOSTICS & AUDIT LOGGING
// ====================================================