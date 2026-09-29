# App Service - CAF Reliability Pillar Assessment

**Date**: 2026-05-07  
**Component**: App Service Module (Bicep)  
**CAF Pillar**: Reliability  
**Status**: âš ï¸ Partial Compliance - 5/10 checks passed

---

## Checklist Results

### âœ… Compliant
- [x] Managed identity configured (SystemAssigned)
- [x] HTTPS enforced (`httpsOnly: true`)
- [x] Minimum TLS 1.2 enforced
- [x] Linux runtime stack specified
- [x] Tagging strategy applied

### âŒ Not Implemented
- [ ] **Auto-scaling configuration** - Manual scaling only (no App Service Plan with auto-scale)
- [ ] **Health probes** - No health check endpoint configured
- [ ] **Backup policy** - No backup configuration
- [ ] **Diagnostic logging** - No diagnostic settings
- [ ] **Staging slots** - No deployment slots for zero-downtime deployment
- [ ] **Application Insights integration** - No monitoring instrumentation
- [ ] **SLA commitment** - No scaling tier for HA (Basic tier = no SLA)
- [ ] **Always On** - Not configured (will cause cold starts)
- [ ] **VNet integration** - No network isolation
- [ ] **Custom domain & SSL** - Not configured (if needed)

---

## Gaps Analysis

### Critical Issues (High Priority)
1. **No Auto-Scaling** - App cannot handle traffic spikes; manual intervention required
2. **No Backup Strategy** - Application data not recoverable
3. **No Monitoring/Logging** - No visibility into application health
4. **Basic Tier SLA** - B1 tier provides no SLA (0%); production requires Standard or higher
5. **No Always On** - Cold starts will impact performance

### Important Issues (Medium Priority)
6. **No Deployment Slots** - Downtime required for deployments
7. **No Health Probes** - Unhealthy instances won't be detected
8. **Missing Application Insights** - Can't diagnose performance issues

### Nice-to-Have (Low Priority)
9. **No VNet Integration** - Network isolation not configured
10. **No Staging Environment** - Testing in production scenario

---

## CAF Reliability Framework Alignment

**Domain**: Reliability  
**Required Standards**:
- âŒ High availability configured (NEEDS FIX - requires Standard+ tier + scaling)
- âŒ Disaster recovery plan (NEEDS FIX - no backup/restore documented)
- âœ… Automatic failover capable (managed by App Service if tier supports it)
- âŒ Health checks and monitoring (NEEDS FIX - no diagnostic logging)

---

## Architecture Documentation vs. Implementation

The ARCHITECTURE.md describes:
- âœ… **Described**: Auto-scaling, deployment slots, 99.95% SLA
- âŒ **NOT in Code**: None of these are implemented!

**Gap**: Architecture describes enterprise best practices but Bicep module deploys a basic, non-HA configuration.

---

## Recommended Code Changes

### 1. Upgrade to Production-Ready Tier

```bicep
// Instead of B1 (Basic), use S1 or P1v2 for production
param appServicePlanSkuName string = 'S1'  // Standard tier minimum
param appServicePlanSkuTier string = 'Standard'
param appServicePlanCapacity int = 2  // Minimum 2 for HA
```

### 2. Enable Auto-Scaling

```bicep
// Add auto-scale rule resource
resource appServiceAutoScale 'Microsoft.Insights/autoscalesettings@2021-05-01-preview' = {
  name: '${appServiceName}-autoscale'
  location: location
  properties: {
    enabled: true
    targetResourceUri: appServicePlan.id
    profiles: [
      {
        name: 'Auto scale profile'
        capacity: {
          minimum: '2'
          maximum: '10'
          default: '2'
        }
        rules: [
          {
            metricTrigger: {
              metricName: 'CpuPercentage'
              metricResourceUri: appServicePlan.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 70
            }
            scaleAction: {
              direction: 'Increase'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT10M'
            }
          }
        ]
      }
    ]
  }
}
```

### 3. Configure Backup

```bicep
resource appServiceBackup 'Microsoft.Web/sites/backups@2021-01-15' = {
  name: '${appServiceName}/backup1'
  properties: {
    backupName: 'AutoBackup'
    storageAccountUrl: 'https://${storageAccountName}.blob.core.windows.net/${backupContainerName}${sasToken}'
    databases: [
      {
        databaseType: 'SqlAzure'
        name: 'sqldb'
        connectionStringSetting: 'DefaultConnection'
      }
    ]
    keepAtLeastOneBackup: true
    retentionInDays: 30
  }
}
```

### 4. Enable Diagnostic Logging

```bicep
resource appServiceDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${appServiceName}-diagnostics'
  scope: appService
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AppServiceHTTPLogs'
        enabled: true
      }
      {
        category: 'AppServiceConsoleLogs'
        enabled: true
      }
      {
        category: 'AppServicePlatformLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}
```

### 5. Add Always On & Health Probes

```bicep
resource appServiceSettings 'Microsoft.Web/sites/config@2021-01-15' = {
  name: '${appServiceName}/web'
  properties: {
    alwaysOn: true  // Prevents cold starts
    numberOfWorkers: 1
    defaultDocuments: ['index.html']
    phpVersion: 'OFF'
    netFrameworkVersion: 'v6.0'
    healthCheckPath: '/health'  // Endpoint for monitoring
    minTlsVersion: '1.2'
    linuxFxVersion: 'DOTNETCORE|6.0'  // Or appropriate stack
  }
}
```

### 6. Add Deployment Slot

```bicep
resource stagingSlot 'Microsoft.Web/sites/slots@2021-01-15' = {
  name: '${appServiceName}/staging'
  location: location
  kind: 'app'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      minTlsVersion: '1.2'
      numberOfWorkers: 1
      defaultDocuments: ['index.html']
      alwaysOn: true
    }
  }
  tags: tags
}

// Slot configuration for swap
resource slotConfig 'Microsoft.Web/sites/config@2021-01-15' = {
  name: '${appServiceName}/slotConfigNames'
  properties: {
    connectionStringNames: [
      'DefaultConnection'
    ]
    appSettingNames: [
      'WEBSITE_ENABLE_SYNC_UPDATE_SITE'
      'WEBSITE_RUN_FROM_PACKAGE'
    ]
  }
}
```

---

## Environment-Specific Recommendations

### Development
```bicep
param environment = 'dev'
param appServicePlanSkuName = 'B1'
param appServicePlanCapacity = 1
param enableAutoScale = false
param enableBackup = false
```

### Production
```bicep
param environment = 'prod'
param appServicePlanSkuName = 'P1v2'  // or S3+
param appServicePlanCapacity = 2
param enableAutoScale = true
param enableBackup = true
param autoScaleMinCapacity = 2
param autoScaleMaxCapacity = 10
```

---

## Testing & Validation

### Recommended Tests
1. **Scaling Test**: Deploy with auto-scale rule, trigger CPU > 70%, verify scales up
2. **Backup Test**: Create backup, corrupt data, restore from backup
3. **Failover Test**: Scale down, verify traffic redirects to other instance
4. **Cold Start Test**: Stop instance, measure response time on first request
5. **Health Probe Test**: Endpoint returns 503, verify instance marked unhealthy

### Bicep Validation
```powershell
# Validate Bicep syntax
bicep build app-service.bicep

# Validate against subscription
az deployment group validate \
  --resource-group rg-test \
  --template-file app-service.bicep \
  --parameters @parameters.json
```

---

## Next Steps

**Priority 1 (Critical)**
1. [ ] Upgrade to Standard tier minimum for production
2. [ ] Implement auto-scaling configuration
3. [ ] Enable Application Insights integration
4. [ ] Configure diagnostic logging to Log Analytics

**Priority 2 (Important)**
5. [ ] Add deployment slots for staging
6. [ ] Configure backup strategy
7. [ ] Enable Always On
8. [ ] Add health check endpoint configuration

**Priority 3 (Enhancement)**
9. [ ] Document RTO/RPO targets
10. [ ] Create runbooks for common failure scenarios

---

## Summary

**Current State**: Basic deployment suitable for dev/test only  
**Production Ready**: No - requires tier upgrade, scaling, and monitoring  
**Remediation Effort**: Medium (2-3 days for full implementation)  
**Risk Level**: High - current config has no HA or backup


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | 59% | Migrated from CAF_ASSESSMENTS/BASIC_WEB_APPLICATION_ASSESSMENT (May 2026). Original Phase 5 audit. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
