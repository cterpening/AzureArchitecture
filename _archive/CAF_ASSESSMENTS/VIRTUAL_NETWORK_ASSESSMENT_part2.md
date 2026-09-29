l
# Test connectivity between subnets
$vm1 = Get-AzVM -ResourceGroupName $rg -Name "vm-web"
$vm2 = Get-AzVM -ResourceGroupName $rg -Name "vm-data"

# Should allow (web to app)
Invoke-AzVMRunCommand -ResourceId $vm1.Id -CommandId "RunPowerShellScript" -ScriptPath "test-connect-app.ps1"

# Should deny (web to RDP)
Invoke-AzVMRunCommand -ResourceId $vm1.Id -CommandId "RunPowerShellScript" -ScriptPath "test-deny-rdp.ps1"
```

### NSG Rule Validation
```bicep
# Bicep linting
bicep build virtual-network.bicep

# Validate syntax
az deployment group validate \
  --resource-group rg-test \
  --template-file virtual-network.bicep \
  --parameters @parameters.json
```

### Flow Log Verification
```kusto
// Query flow logs in Log Analytics
AzureNetworkAnalytics_CL
| where flowType_s == "MaliciousFlow"
| summarize Count = count() by SourceIP, DestinationIP
| top 10 by Count
```

---

## Security Rule Matrix

| Source Subnet | Dest Subnet | Port | Action | Purpose |
|---|---|---|---|---|
| Internet | Web | 443 | Allow | HTTPS inbound |
| Internet | Web | 80 | Allow | HTTP inbound |
| Internet | Web | 3389 | Deny | Block RDP |
| Web | App | 443 | Allow | App tier communication |
| App | Data | 1433 | Allow | SQL database access |
| Data | * | * | Deny | Default deny for data tier |
| Mgmt | * | * | Allow | Management access |
| * | * | * | Deny | Default deny all |

---

## Next Steps

**Priority 1 (Critical)**
1. [ ] Remove empty NSG; define proper security rules
2. [ ] Create multi-subnet architecture (web, app, data, mgmt)
3. [ ] Assign NSGs to each subnet with appropriate rules
4. [ ] Enable NSG flow logs and diagnostics

**Priority 2 (Important)**
5. [ ] Enable service endpoints for Azure services
6. [ ] Configure DNS settings (custom if needed)
7. [ ] Enable DDoS protection
8. [ ] Set up private endpoints for PaaS services

**Priority 3 (Enhancement)**
9. [ ] Configure VNet peering for hub-spoke topology
10. [ ] Document network architecture diagram
11. [ ] Create network monitoring dashboards
12. [ ] Implement Network Watcher integration

---

## Summary

**Current State**: Bare VNet with empty NSG (completely open)  
**Production Ready**: No - CRITICAL security risk  
**Remediation Effort**: High (3-5 days for full implementation)  
**Risk Level**: CRITICAL - No network segmentation or access controls  

**Key Issue**: NSG is created but has ZERO rules. Any subnet using this NSG is **completely open to all traffic**. This must be fixed immediately.
