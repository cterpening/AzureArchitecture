rviceIdentityId
  }
}

resource sqlDatabaseRole 'Microsoft.Sql/servers/databases/roleAssignments@2021-02-01' = {
  parent: sqlDatabase
  name: '${appServiceName}-db-owner'
  properties: {
    principalId: appServiceIdentityId
    roleId: 'db_owner'  // Or more restrictive role
  }
}
```

### 10. Vulnerability Assessment

```bicep
param storageContainerName string

resource vulnerabilityAssessment 'Microsoft.Sql/servers/vulnerabilityAssessments@2023-05-01-preview' = {
  parent: sqlServer
  name: 'Default'
  properties: {
    storageContainerPath: 'https://${storageAccountName}.blob.core.windows.net/${storageContainerName}'
    storageAccountAccessKey: storageAccountKey
    recurringScans: {
      isEnabled: true
      emailSubscriptionAdmins: true
      emails: [
        'security-team@company.com'
      ]
    }
  }
}
```

---

## Environment-Specific Recommendations

### Development
```bicep
param enableAuditing = false
param enableThreatDetection = false
param enableVulnerabilityAssessment = false
param auditRetentionDays = 7
```

### Production
```bicep
param enableAuditing = true
param enableThreatDetection = true
param enableVulnerabilityAssessment = true
param auditRetentionDays = 90
param enableGeoReplication = true
param geoReplicationPartner = 'eastus2'
```

---

## Testing & Validation

### Auditing Verification
```sql
-- Query audit logs
SELECT 
  audit_id,
  principal_name,
  statement,
  succeeded,
  event_time
FROM sys.fn_get_audit_file
ORDER BY event_time DESC;
```

### Threat Detection Test
```sql
-- Test alert: Multiple failed logins
FOR i = 1 TO 20
  EXEC sp_executesql N'SELECT 1' -- Will fail with wrong user
END;
```

### Encryption Verification
```sql
-- Check TDE status
SELECT 
  database_name,
  encryption_state
FROM sys.dm_database_encryption_keys
WHERE database_id = DB_ID();
```

---

## Next Steps

**Priority 1 (Critical)**
1. [ ] Enable auditing at server and database level
2. [ ] Enable Advanced Threat Detection
3. [ ] Configure private endpoint (replace "Allow Azure Services")
4. [ ] Enable diagnostic logging to Log Analytics
5. [ ] Implement managed identity authentication

**Priority 2 (Important)**
6. [ ] Enable vulnerability assessment
7. [ ] Configure backup long-term retention
8. [ ] Set up geo-replication for production
9. [ ] Enable Transparent Data Encryption (explicit)
10. [ ] Configure firewall rules (remove "Allow Azure Services")

**Priority 3 (Enhancement)**
11. [ ] Implement data masking for sensitive columns
12. [ ] Set up continuous compliance monitoring
13. [ ] Create compliance dashboards

---

## Summary

**Current State**: Bare database with minimal security (only TLS 1.2)  
**Production Ready**: No - Missing auditing, threat detection, network isolation  
**Remediation Effort**: Medium (2-3 days)  
**Risk Level**: High - No audit trail or threat detection  

**Key Issues**:
1. No auditing = compliance violations undetected
2. Firewall rule "Allow Azure Services" = open to all Azure customers
3. No private endpoints = data transits public internet
4. No diagnostics = troubleshooting blind
