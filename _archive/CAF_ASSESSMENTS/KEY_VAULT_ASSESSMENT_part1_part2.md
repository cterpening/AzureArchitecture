========================

resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${keyVaultName}-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 365  // 1 year retention for audit
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        timeGrain: 'PT1M'
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
  }
}

// ============================================================================
// RBAC: Grant Managed Identity Access (Least Privilege)
// ============================================================================

var secretsUserRoleId = '4633458b-17de-408a-b874-0445c86b69e6'  // Key Vault Secrets User
var secretsOfficerRoleId = 'b86a8fe4-44ce-4948-aee5-eccb2c155090'  // Key Vault Secrets Officer

// For app services (read-only access)
resource kvAppServiceAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(logAnalyticsWorkspaceId)) {
  scope: keyVault
  name: guid(keyVault.id, 'appservice', 'SecretsUser')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', secretsUserRoleId)
    principalId: 'placeholder'  // Inject managed identity principal ID
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

output keyVaultId string = keyVault.id
output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri
```

### 2. Network Isolation Module

See Part 2 for private endpoint configuration and network ACL setup.

---

## Testing & Validation

### Verify Purge Protection
```bash
az keyvault show --name my-keyvault --query properties.enablePurgeProtection
# Expected output: true
```

### Test Network ACLs
```bash
# Should fail from internet
curl https://my-keyvault.vault.azure.net/secrets/ \
  -H "Authorization: Bearer $TOKEN"
# Expected: 403 Forbidden (network policy denied)

# Should succeed from allowed subnet
```

### Query Audit Logs
```kusto
AzureDiagnostics
| where ResourceType == "VAULTS"
| where OperationName == "SecretGet" or OperationName == "SecretList"
| project TimeGenerated, OperationName, SourceIP, identity_claim_oid_s
```

---

## CAF Compliance Checklist

- [x] **Encryption**: TLS in transit, platform-managed at rest
- [x] **Access Control**: RBAC with managed identities
- [ ] **Network Isolation**: Private endpoints, network ACLs (TO BE ADDED)
- [ ] **Audit Logging**: AuditEvent category to Log Analytics (TO BE ADDED)
- [ ] **Secret Rotation**: TTL policy enforcement (TO BE ADDED)
- [ ] **Disaster Recovery**: Backup/restore procedures (TO BE ADDED)
- [x] **Tagging**: CAF naming and tagging applied
- [ ] **Documentation**: Runbooks for rotation, recovery (TO BE ADDED)

---

## Implementation Roadmap

**Phase 1 (CRITICAL - This Sprint)**
1. [ ] Enable purge protection on all Key Vaults
2. [ ] Add network ACLs (deny by default)
3. [ ] Configure diagnostic logging to Log Analytics
4. [ ] Update all references to use RBAC instead of access policies

**Phase 2 (IMPORTANT - Next Sprint)**
5. [ ] Add private endpoints for network isolation
6. [ ] Implement secret rotation policies
7. [ ] Document rotation procedures
8. [ ] Set up automated compliance checks

**Phase 3 (ROADMAP)**
9. [ ] Backup/recovery automation
10. [ ] Advanced threat protection
11. [ ] Custom RBAC roles
12. [ ] Cross-region disaster recovery

---

## Summary

**Current State**: 🟡 Partial Compliance (4/10)  
**Target State**: ✅ Full Compliance (10/10)  
**Effort**: 2-3 days per environment  
**Risk**: CRITICAL - Unremediable, data loss possible  
**Production Readiness**: NOT READY - Must remediate

**Key Takeaway**: Key Vault is fundamental to security. Current implementations lack network isolation, audit logging, and recovery protection. These gaps must be closed before production deployment.
