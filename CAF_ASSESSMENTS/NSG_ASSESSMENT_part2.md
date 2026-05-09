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
| Audit Trail | 🔴 None | 🟢 Complete |
| Rule Effectiveness | 🟡 Unknown | 🟢 Validated |
| Attack Detection | 🔴 Limited | 🟢 Monitored |
| Compliance | 🟡 Partial | 🟢 Full |
| Maintenance | 🔴 Manual/Error-prone | 🟢 Automated/IaC |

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
