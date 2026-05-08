GEMENTSERVICE"
| where operationName_s contains "GatewayLogs"
| project TimeGenerated, apiId_s, operationId_s, responseCode_d, totalTime_d
| order by totalTime_d desc

# Show failed API calls
AzureDiagnostics
| where ResourceType == "APIMANAGEMENTSERVICE"
| where responseCode_d >= 400
| project TimeGenerated, apiId_s, clientIP_s, responseCode_d
| order by TimeGenerated desc
```

### Common Troubleshooting Commands

```bash
# Check Application Gateway health
az network application-gateway show \
  --resource-group <rg> \
  --name <appgw-name>

# Get backend health status
az network application-gateway show-backend-health \
  --resource-group <rg> \
  --name <appgw-name>

# Get APIM status
az apim show \
  --resource-group <rg> \
  --name <apim-name>

# Get diagnostic setting
az monitor diagnostic-settings show \
  --resource-group <rg> \
  --resource-type Microsoft.Network/applicationGateways \
  --resource <appgw-name>
```

### Common Issues and Solutions

**Issue: 502 Bad Gateway**
- Check backend health probes in portal
- Verify backend service is running
- Check NSG rules allow traffic
- Review backend HTTP settings (protocol, port, host name)

**Issue: SSL Certificate Errors**
- Verify certificate is uploaded to Application Gateway
- Check certificate expiration date
- Verify certificate matches hostname
- Check Key Vault access permissions

**Issue: High Latency**
- Check capacity unit utilization
- Review backend response times
- Enable auto-scaling
- Check network bandwidth

**Issue: WAF Blocking Legitimate Traffic**
- Review WAF logs for rule matches
- Test in Detection mode first
- Add exclusions for known false positives
- Adjust rule thresholds

**Issue: APIM Connection Failures**
- Verify NSG rules allow HTTPS (443) to APIM subnet
- Check APIM VNet integration configuration
- Verify Application Gateway can resolve APIM FQDN
- Review private DNS zone configuration

## Additional Resources

- [Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [WAF Tuning Guide](https://learn.microsoft.com/en-us/azure/web-application-firewall/)
- [Kusto Query Language Reference](https://learn.microsoft.com/en-us/azure/data-explorer/kusto/query/)
