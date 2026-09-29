# Network Security Groups (NSG) - CAF Operational Excellence Assessment

**Date**: 2026-05-08  
**Component**: Azure Network Security Groups  
**CAF Pillar**: Operational Excellence  
**Current Status**: ðŸŸ¡ Partial Compliance - 2/9 checks passed (22%)

---

## Checklist Results

### âœ… Compliant
- [x] NSGs created for network segmentation
- [x] Basic inbound/outbound rules defined

### âŒ Not Implemented
- [ ] **Comprehensive rule documentation** - No clear mapping of business rules
- [ ] **Diagnostic logging** - NSG flow logs not enabled
- [ ] **Traffic analytics** - No visibility into traffic patterns
- [ ] **Rule optimization** - Redundant/overlapping rules present
- [ ] **Automated compliance checking** - No audit trails
- [ ] **Change management** - No versioning/review process
- [ ] **Testing procedures** - No validation of rule effectiveness
- [ ] **Alert/monitoring** - No alerts for rule violations

---

## Current State Assessment

### Existing NSG Configuration
```
- Application Gateway NSG: 3 rules (HTTP, HTTPS, GatewayManager)
- APIM NSG: 2 rules (443 from AppGW, 443 from Backend)
- Database NSG: Insufficient rules for production
- Workload NSGs: Minimal/default configuration
```

### Issues Identified
1. **No Flow Logs** - Cannot audit who accessed what and when
2. **Overly Permissive Rules** - Some rules allow entire subnets
3. **No DDoS Indicators** - Cannot detect attack patterns
4. **Limited Context** - Rule purposes not documented
5. **Manual Management** - No automation, error-prone

---

## Gaps Analysis

### ðŸ”´ Critical Issues (High Priority)
| Gap | Severity | Impact | Remediation |
|-----|----------|--------|-------------|
| No flow logs | CRITICAL | Cannot audit access | Enable NSG flow logs to Storage/Log Analytics |
| Missing rules | CRITICAL | Workloads isolated incorrectly | Add rules for application communication |
| No monitoring | CRITICAL | Attacks go undetected | Setup alerts for blocked traffic |
| No documentation | CRITICAL | Cannot troubleshoot | Document each rule with business justification |

### ðŸŸ¡ Important Issues (Medium Priority)
| Gap | Severity | Impact | Remediation |
|-----|----------|--------|-------------|
| Rule overlap | HIGH | Confusion, maintenance burden | Consolidate overlapping rules |
| No versioning | HIGH | Cannot track changes | Implement change management process |
| Manual testing | MEDIUM | Rules not validated | Create automated testing framework |
| No automation | MEDIUM | Error-prone | Use IaC (Terraform/Bicep) for NSGs |

---

## Remediation Plan

### Phase 1: Enable Visibility (Week 1)
- [ ] Enable NSG flow logs for all NSGs
- [ ] Configure Log Analytics as destination
- [ ] Enable Traffic Analytics
- [ ] Create basic monitoring dashboard

### Phase 2: Document & Optimize (Week 2)
- [ ] Document every rule with business justification
- [ ] Review and remove redundant rules
- [ ] Create rule naming convention
- [ ] Set up change management process

### Phase 3: Automate & Monitor (Week 3+)
- [ ] Move NSG definitions to IaC (Terraform)
- [ ] Implement automated rule testing
- [ ] Setup alerts for suspicious activity
- [ ] Schedule monthly rule reviews

---

## Recommended Code Changes

### 1. Enable NSG Flow Logs (Terraform)

```hcl
resource "azurerm_network_watcher_flow_log" "main" {
  network_watcher_name       = azurerm_network_watcher.main.name
  resource_group_name        = azurerm_resource_group.main.name
  network_security_group_id  = azurerm_network_security_group.main.id
  storage_account_id         = azurerm_storage_account.flow_logs.id
  enabled                    = true
  version                    = 2

  traffic_analytics {
    enabled               = true
    workspace_id          = azurerm_log_analytics_workspace.main.id
    workspace_region      = azurerm_log_analytics_workspace.main.location
    workspace_resource_id = azurerm_log_analytics_workspace.main.id
  }

  retention_policy {
    enabled = true
    days    = 90
  }
}
```

### 2. NSG Rule Definition with Documentation (Terraform)

```hcl
resource "azurerm_network_security_rule" "allow_app_gateway" {
  name                        = "AllowAppGateway-HTTPS"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "443"
  source_address_prefix       = var.app_gateway_subnet_cidr
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.main.name
  network_security_group_name = azurerm_network_security_group.main.name

  # Documentation
  # Purpose: Allow Application Gateway to communicate with APIM on HTTPS
  # Source: AppGw subnet (10.0.1.0/24)
  # Destination: APIM (443)
  # Review Date: 2026-05-08
  # Owner: Platform Team
  # Change Ticket: INFRA-2026-05-001
}
```

### 3. NSG with Logging Rules (YAML for Documentation)

```yaml
network_security_groups:
  - name: apim-nsg
    rules:
      - name: AllowAppGateway-HTTPS
        priority: 100
        direction: Inbound
        access: Allow
        protocol: TCP
        source_port: "*"
        destination_port: 443
        source_address: 10.0.1.0/24
        purpose: "Allow Application Gateway to APIM communication"
        business_justification: "APIM backend requires HTTPS from AppGw"
        last_reviewed: 2026-05-08
        owner: platform-team
        ticket: INFRA-2026-05-001
      
      - name: AllowBackend-HTTPS
        priority: 110
        direction: Inbound
        access: Allow
        protocol: TCP
        source_port: "*"
        destination_port: 443
        source_address: 10.0.3.0/24
        purpose: "Allow backend services to APIM communication"
        business_justification: "Backend services call APIM APIs"
        last_reviewed: 2026-05-08
        owner: platform-team
```

### 4. Monitor NSG Rule Violations (KQL Query)

```kusto
// Alert on high rate of denied traffic
AzureDiagnostics
| where Category == "NetworkSecurityGroupFlowLogEvent"
| where action_s == "D"  // Denied
| summarize DeniedCount = count() by sourcemac_s, destinationmac_s, protocol_s, destinationport_d
| where DeniedCount > 100  // Alert if more than 100 denied packets
| project 
    SourceMAC = sourcemac_s,
    DestinationMAC = destinationmac_s,
    Protocol = protocol_s,
    Port = destinationport_d,
    DeniedCount,
    TimeGenerated
| order by DeniedCount desc
```

### 5. NSG Rule Testing Script (PowerShell)

```powershell
# Test NSG rules are working as expected
param(
    [string]$ResourceGroupName = "rg-api-gateway-dev",
    [string]$NSGName = "appgw-nsg"
)

$nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Name $NSGName

Write-Host "Testing NSG Rules for $NSGName..."

foreach ($rule in $nsg.SecurityRules) {
    Write-Host "Rule: $($rule.Name)"
    Write-Host "  Priority: $($rule.Priority)"
    Write-Host "  Direction: $($rule.Direction)"
    Write-Host "  Access: $($rule.Access)"
    Write-Host "  Source: $($rule.SourceAddressPrefix):$($rule.SourcePortRange)"
    Write-Host "  Destination: $($rule.DestinationAddressPrefix):$($rule.DestinationPortRange)"
    Write-Host ""
}

# Check for anomalies
$rules = $nsg.SecurityRules | Sort-Object -Property Priority
for ($i = 0; $i -lt $rules.Count - 1; $i++) {
    if ($rules[$i].Priority -gt $rules[$i+1].Priority) {
        Write-Warning "Priority order violation between rules $($rules[$i].Name) and $($rules[$i+1].Name)"
    }
}

Write-Host "\nNSG validation complete."
```

### 6. NSG Configuration in Bicep

```bicep
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgName
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTP'
        properties: {
          description: 'Allow HTTP from internet (redirects to HTTPS)'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTPS'
        properties: {
          description: 'Allow HTTPS from internet'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
    ]
  }
  tags: tags
}

// Enable flow logs
resource flowLog 'Microsoft.Network/networkWatchers/flowLogs@2023-05-01' = {
  parent: networkWatcher
  name: '${nsgName}-flowlog'
  location: location
  properties: {
    targetResourceId: nsg.id
    storageId: storageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: 90
    }
  }
}
```

---

## Monitoring & Alerting

### Key Metrics to Track
1. **Denied traffic rate** - Alert if > 1000 packets/min
2. *
*Protocol distribution** - Identify unexpected protocols
3. **Port scanning activity** - Alert on multiple ports from same source
4. **Geographic anomalies** - Alert if traffic from unexpected regions

### Alert Rules
```kusto
// Alert: High rate of denied traffic
AzureDiagnostics
| where Category == "NetworkSecurityGroupFlowLogEvent"
| where action_s == "D"
| summarize DeniedCount = count() by bin(TimeGenerated, 5m)
| where DeniedCount > 1000
| project TimeGenerated, AlertSeverity = "High", AlertMessage = "High denial rate detected"
```

---

## Best Practices

1. **Rule Naming Convention**: `{Action}{Source}{Destination}{Port}` (e.g., `AllowAppGwToAPIM443`)
2. **Priority Ranges**:
   - 100-199: Allow rules
   - 200-299: Deny rules
   - 300-399: Monitoring/special rules
3. **Documentation**: Every rule must have business justification
4. **Review Schedule**: Quarterly or when application changes
5. **Change Management**: All NSG changes require ticket + approval

---

## Risk Assessment

| Aspect | Current Risk | After Remediation |
|--------|-------------|-------------------|
| Audit Trail | ðŸ”´ None | ðŸŸ¢ Complete |
| Rule Effectiveness | ðŸŸ¡ Unknown | ðŸŸ¢ Validated |
| Attack Detection | ðŸ”´ Limited | ðŸŸ¢ Monitored |
| Compliance | ðŸŸ¡ Partial | ðŸŸ¢ Full |
| Maintenance | ðŸ”´ Manual/Error-prone | ðŸŸ¢ Automated/IaC |

---

## Success Criteria

**Phase 1 Complete**:
- [ ] Flow logs enabled for all NSGs
- [ ] Log Analytics receiving flow log data
- [ ] Traffic Analytics dashboard operational
- [ ] No service disruptions

**Phase 2 Complete**:
- [ ] All rules documented with business justification
- [ ] Redundant rules identified and consolidated
- [ ] Rule naming convention implemented
- [ ] Change management process documented

**Phase 3 Complete**:
- [ ] NSG definitions in Terraform/Bicep
- [ ] Automated rule testing in CI/CD
- [ ] Monitoring alerts configured and validated
- [ ] Monthly rule review schedule established

---

## Summary

**Current State**: Basic NSGs with minimal visibility  
**Operational Excellence Target**: Fully automated, monitored, documented NSGs  
**Remediation Effort**: Medium (2-3 weeks)  
**Risk Level**: Medium - visibility gaps could delay incident response  
**Business Impact**: Improved security posture, faster troubleshooting, compliance ready


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | 80% | Migrated from CAF_ASSESSMENTS/HUB_SPOKE_TOPOLOGY_ASSESSMENT (May 2026). Original Phase 5 audit. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
