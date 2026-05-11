## Remediation Priority Matrix

| Gap | Severity | Effort | Impact | Timeline |
|-----|----------|--------|--------|----------|
| Diagnostic settings | CRITICAL | 1h | Compliance, troubleshooting | Pre-prod |
| DR procedures | CRITICAL | 2h | Failure recovery | Pre-prod |
| End-to-end SSL | HIGH | 1h | Data protection | Pre-prod |
| HTTP redirect | HIGH | 30m | User experience | Pre-prod |
| Alerts | HIGH | 2h | Incident detection | Pre-prod |
| Multi-region | MEDIUM | 3-5d | HA/failover | Post-prod |
| Cert automation | MEDIUM | 2h | Operational ease | Post-prod |
| Cost alerts | MEDIUM | 15m | Budget control | Post-prod |

---

## Comparison to Data Lake Architecture

| Aspect | API Gateway | Data Lake | Winner |
|--------|------------|-----------|--------|
| Security compliance | 83% | 100% | Data Lake |
| Reliability | 62% | 100% | Data Lake |
| Ops Excellence | 100% | 100% | Tie |
| Performance | 100% | 100% | Tie |
| Cost Optimization | 70% | 100% | Data Lake |
| **Overall** | **82%** | **100%** | **Data Lake** |
| Production Ready | Conditional | Immediate | Data Lake |

**Insight**: Data Lake is production-ready immediately. API Gateway requires 2-3 hours post-deployment remediation.

---

## Monitoring Queries

### WAF Block Rate
```kusto
AzureDiagnostics
| where ResourceType == "APPLICATIONGATEWAYS"
| where Category == "ApplicationGatewayFirewallLog"
| where action_s == "Blocked"
| summarize BlockedCount = count() by bin(TimeGenerated, 5m), ruleId_s
| sort by TimeGenerated desc
```

### Application Gateway Latency
```kusto
AzureDiagnostics
| where ResourceType == "APPLICATIONGATEWAYS"
| where Category == "ApplicationGatewayAccessLog"
| summarize
    P50_latency = percentile(timeTaken_d, 50),
    P95_latency = percentile(timeTaken_d, 95),
    P99_latency = percentile(timeTaken_d, 99),
    AvgLatency = avg(timeTaken_d)
  by bin(TimeGenerated, 5m)
| sort by TimeGenerated desc
```

### APIM API Call Success Rate
```kusto
AzureDiagnostics
| where ResourceType == "APIMANAGEMENT"
| where Category == "GatewayLogs"
| summarize
    SuccessRate = (todouble(countif(httpStatus_d < 400)) / count()) * 100,
    TotalCalls = count(),
    ErrorCount = countif(httpStatus_d >= 400)
  by bin(TimeGenerated, 1h)
```

### Certificate Expiry Alert
```kusto
AzureDiagnostics
| where ResourceType == "KEYVAULT"
| where Category == "AuditEvent"
| where operationName_s == "CertificateExpired" or operationName_s == "CertificateNearExpiry"
| project TimeGenerated, objectName_s, operationName_s, callerIpAddress_s
```

---

## Security Hardening Checklist

- [ ] WAF rules tuned and validated (reduce false positives)
- [ ] WAF in Prevention mode (not Detection)
- [ ] HTTP-to-HTTPS redirect implemented
- [ ] End-to-end SSL configured
- [ ] Certificate pinning enabled (if required)
- [ ] Rate limiting policies configured
- [ ] IP whitelisting for management endpoints
- [ ] DDoS Standard protection enabled (optional but recommended)
- [ ] Private Endpoints for Key Vault (optional)
- [ ] NSG flow logs enabled
- [ ] Storage account for WAF logs configured
- [ ] Azure Sentinel integration (optional)

---

## Scaling Capacity Planning

### Application Gateway Capacity Units

| Use Case | Min Capacity | Peak Capacity | Cost/Month |
|----------|--------------|---------------|------------|
| Dev/Test | 2 units | 5 units | $60 |
| Small prod (100 RPS) | 2 units | 10 units | $100 |
| Medium prod (500 RPS) | 4 units | 20 units | $180 |
| Large prod (1000+ RPS) | 8 units | 32 units | $300 |

**Formula**: Cost ≈ (Min * $5 + Peak * $8) / hour

### APIM Unit Capacity

| SKU | Units | Throughput | Cost/Month |
|-----|-------|-----------|------------|
| Developer | 1 | ~1000 req/s | $50 |
| Standard | 1-4 | ~2000 req/s per unit | $750 + $200/unit |
| Premium | 1-∞ | ~10,000 req/s per unit | $3,800 + $400/unit |

---

## Operational Procedures

### Adding New Backend Service

1. **Deploy service to backend subnet**
   ```bash
   # Ensure service is on 10.0.3.0/24 subnet
   # Configure health check endpoint (/health)
   ```

2. **Add backend address pool**
   ```bash
   az network application-gateway address-pool create \
     --gateway-name api-gateway-prod-appgw \
     --resource-group rg-api-gateway-prod \
     --name new-service-pool \
     --servers <service-ip-or-fqdn>
   ```

3. **Configure health probe**
   ```bash
   az network application-gateway probe create \
     --gateway-name api-gateway-prod-appgw \
     --resource-group rg-api-gateway-prod \
     --name new-service-probe \
     --protocol Https \
     --path /health \
     --host-name <service-host>
   ```

4. **Add routing rule**
   ```bash
   az network application-gateway rule create \
     --gateway-name api-gateway-prod-appgw \
     --resource-group rg-api-gateway-prod \
     --name new-service-rule \
     --http-listener http-listener \
     --rule-type PathBasedRouting \
     --address-pool new-service-pool \
     --http-settings apim-backend-settings
   ```

5. **Test routing**
   ```bash
   curl -k https://<appgw-ip>/new-service/health
   ```

### Certificate Rotation

1. **Generate/obtain new certificate**
   ```bash
   # Upload to Key Vault
   az keyvault certificate import \
     --vault-name kv-api-gateway-prod-xxx \
     --name api-gateway-cert-new \
     --file certificate.pfx \
     --password <password>
   ```

2. **Update Application Gateway listener**
   ```bash
   az network application-gateway http-listener update \
     --gateway-name api-gateway-prod-appgw \
     --resource-group rg-api-gateway-prod \
     --name https-listener \
     --ssl-cert-name api-gateway-cert-new
   ```

3. **Verify SSL connection**
   ```bash
   openssl s_client -connect <appgw-ip>:443
   ```

4. **Archive old certificate**
   ```bash
   az keyvault certificate backup \
     --vault-name kv-api-gateway-prod-xxx \
     --name api-gateway-cert-old \
     --file cert-backup.backup
   ```

### Incident Response: WAF False Positives

1. **Identify false positive** (check WAF logs)
   ```kusto
   AzureDiagnostics
   | where action_s == "Blocked"
   | where httpStatus_s != "403"
   ```

2. **Review rule** (identify problematic rule)
   ```kusto
   AzureDiagnostics
   | where ruleId_s == "920200"
   | project message_s, details_s
   ```

3. **Switch to Detection mode** (reduce impact)
   ```bash
   az network application-gateway waf-policy update \
     --name appgw-waf \
     --resource-group rg-api-gateway-prod \
     --set properties.policySettings.mode=Detection
   ```

4. **Adjust rule** (whitelist or disable)
   ```bash
   # Create custom rule to exclude endpoint
   az network application-gateway waf-policy managed-rule group-override list
   ```

5. **Switch back to Prevention** (after validation)
   ```bash
   az network application-gateway waf-policy update \
     --name appgw-waf \
     --resource-group rg-api-gateway-prod \
     --set properties.policySettings.mode=Prevention
   ```

---

## Troubleshooting Guide

### Application Gateway Returns 502/503

**Symptoms**: Gateway errors, backend timeout

**Diagnosis**:
```kusto
AzureDiagnostics
| where httpStatus_d >= 500
| summarize Count = count() by httpStatus_d, backendAddressPool_s
| sort by Count desc
```

**Resolution**:
1. Check backend health: `az network application-gateway address-pool show`
2. Verify health probe passes: Test `/health` endpoint
3. Check NSG rules allow backend traffic
4. Verify backend service listening on correct port
5. Check Application Gateway capacity not exhausted

### APIM Cannot Access Key Vault

**Symptoms**: Certificate not loading, deployment fails

**Diagnosis**:
```bash
az keyvault secret show \
  --vault-name kv-api-gateway-prod-xxx \
  --name api-gateway-cert
```

**Resolution**:
1. Verify APIM managed identity has Key Vault Secret Officer role
2. Check Key Vault network ACLs allow APIM subnet
3. Verify certificate exists and not expired
4. Check Key Vault not in soft-deleted state

### High Latency on APIM

**Symptoms**: Slow API responses, timeout errors

**Diagnosis**:
```kusto
AzureDiagnostics
| where ResourceType == "APIMANAGEMENT"
| where totalTime_d > 5000  // > 5 seconds
| summarize AvgLatency = avg(totalTime_d), Count = count() by operationName_s
| sort by AvgLatency desc
```

**Resolution**:
1. Identify slowest API operation
2. Check backend service response time
3. Review APIM policies for blocking operations
4. Consider caching frequently accessed APIs
5. Scale APIM capacity if at limit

---

## Conclusion

The **API Gateway with Application Gateway reference architecture** provides a solid foundation for API management with strong security and operational controls. The architecture is **conditionally production-ready** with approximately **2-3 hours** of post-deployment remediation required to address critical gaps (diagnostics, DR procedures, end-to-end SSL).

**Recommended Action**: Deploy to production with explicit remediation plan and follow up within first week to complete critical gap remediation.
