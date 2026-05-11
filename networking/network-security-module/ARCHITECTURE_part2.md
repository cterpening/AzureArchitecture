
- High availability NSG configuration
- Failover-friendly design
- Service endpoint resilience

✅ **Cost Optimization**
- Service endpoints eliminate data transfer costs
- Flow logs retention configurable
- No unnecessary premium SKUs

---

## Security Considerations

### Network Isolation
- **Data Tier**: Most restrictive - only accepts traffic from app tier
- **App Tier**: Accepts from web and management, denies all others
- **Web Tier**: Public-facing but blocks direct database access
- **Management**: Limited to admin IP with RDP access

### Denied by Default
All NSGs follow "deny by default, allow by exception" principle

### No Direct Internet Access
Data tier has no internet outbound - communication only via app tier

---

## Troubleshooting

### Check Flow Logs

```kusto
// Query NSG flow logs in Log Analytics
AzureNetworkAnalytics_CL
| where TimeGenerated > ago(1d)
| where (SourceIP == "10.0.1.10" or DestinationIP == "10.0.1.10")
| project TimeGenerated, SourceIP, DestinationIP, DestinationPort, Action, AllowedOutFlows, DeniedInFlows
```

### Validate NSG Rules

```bash
# List all rules in NSG
az network nsg rule list \
  --resource-group rg-network \
  --nsg-name nsg-app-web-prod
```

### Test Connectivity

```powershell
# From VM in web subnet to app subnet
$sourceVm = Get-AzVM -ResourceGroupName rg-network -Name vm-web
$destPort = 443

Invoke-AzVMRunCommand -ResourceId $sourceVm.Id \
  -CommandId "RunPowerShellScript" \
  -ScriptPath "test-connectivity.ps1"
```

---

## Next Steps

1. Deploy this module to your network resource group
2. Update reference architectures to use this module
3. Configure flow logs with storage account and Log Analytics
4. Set up monitoring dashboards in Log Analytics
5. Document network-specific runbooks for your operations team
