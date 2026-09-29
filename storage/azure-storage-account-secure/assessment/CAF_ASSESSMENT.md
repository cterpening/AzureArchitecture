# Storage Account - CAF Security Pillar Assessment

**Date**: 2026-05-07  
**Component**: Storage Account (Bicep Module)  
**CAF Pillar**: Security  
**Status**: âš ï¸ Partial Compliance - 4/8 checks passed

---

## Checklist Results

### âœ… Compliant
- [x] HTTPS enforced (`supportsHttpsTraffic: true`)
- [x] Public access disabled (`allowBlobPublicAccess: false`)
- [x] Minimum TLS 1.2 enforced
- [x] Tagging strategy applied

### âŒ Not Implemented
- [ ] **Encryption at-rest (explicit)** - Azure Storage encrypts by default, but best practice is explicit configuration
- [ ] **Immutable storage policy** - No blob immutability configured
- [ ] **Soft delete enabled** - No deletion protection policy
- [ ] **Diagnostic logging enabled** - No logging configuration present
- [ ] **Access keys rotation policy** - No key rotation automation
- [ ] **Network endpoints restricted** - No firewall or VNet restrictions
- [ ] **Managed identity usage** - Not configured for authentication

---

## Gaps Analysis

### Critical Issues (High Priority)
1. **No Diagnostic Logging** - Required for audit trails and compliance
2. **No Network Isolation** - Storage account publicly accessible (via service endpoints)
3. **No Managed Identity** - Credentials must be managed manually

### Important Issues (Medium Priority)
4. **No Encryption Specification** - Implicit encryption; explicit configuration required for compliance proof
5. **No Soft Delete** - Data deletion cannot be recovered

### Nice-to-Have (Low Priority)
6. **No Access Key Rotation** - Manual rotation required
7. **No Immutable Policy** - Some compliance scenarios require this

---

## Remediation Plan

### Phase 1: Critical Fixes
- Add diagnostic logging (Log Analytics workspace integration)
- Add network firewall configuration (VNet restrictions, IP allowlists)
- Add managed identity parameters for service authentication

### Phase 2: Enhanced Security
- Add explicit encryption configuration
- Add soft delete policy
- Add backup/redundancy strategy (GRS recommended for production)

### Phase 3: Compliance
- Add immutable blob storage option
- Add access key rotation recommendation in documentation

---

## CAF Governance Framework Alignment

**Domain**: Security & Compliance  
**Required Standards**:
- âœ… Encryption enabled (implicit)
- âŒ Network access restricted by default (NEEDS FIX)
- âŒ Identities use Azure AD (NEEDS MANAGED IDENTITY)
- âŒ Audit logging enabled (NEEDS FIX)

---

## Recommended Code Changes

```bicep
// Add to storage-account.bicep

// Diagnostic logging
resource storageAccountDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${storageAccountName}-diagnostics'
  scope: storageAccount
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'StorageRead'
        enabled: true
      }
      {
        category: 'StorageWrite'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Transaction'
        enabled: true
      }
    ]
  }
}

// Network rules
resource storageAccountNetworkRules 'Microsoft.Storage/storageAccounts/networkAcls@2021-04-01' = {
  name: '${storageAccountName}/default'
  properties: {
    defaultAction: 'Deny'
    bypass: 'AzureServices'
    virtualNetworkRules: [
      {
        id: '${vnetId}/subnets/${subnetName}'
        action: 'Allow'
      }
    ]
  }
}

// Soft delete for blobs
resource blobServices 'Microsoft.Storage/storageAccounts/blobServices@2021-04-01' = {
  name: '${storageAccountName}/default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}
```

---

## Next Steps
1. Review recommendations with infrastructure team
2. Prioritize critical fixes (diagnostic logging, network isolation)
3. Update Bicep module with improvements
4. Test changes in dev environment
5. Document managed identity usage patterns
6. Move to "In Review" status once code updated


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~65% | Migrated from CAF_ASSESSMENTS/STORAGE_ACCOUNT_ASSESSMENT (May 2026). Original Phase 5 audit. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
