# Multi-Region Web App - Example Operations Guide

This directory contains example guidance for validating and operating the deployed multi-region web app.

## Validation Scenarios

### 1. Verify Regional App Endpoints
After deployment, confirm both regional web apps respond:

```bash
az webapp list --resource-group multiregionweb-rg --output table
curl https://<primary-app-hostname>
curl https://<secondary-app-hostname>
```

### 2. Verify Traffic Manager Resolution
Check the DNS endpoint:

```bash
nslookup tm-multiregionweb-prod.trafficmanager.net
curl -I https://tm-multiregionweb-prod.trafficmanager.net
```

### 3. Simulate Failover
To test failover safely:
1. Stop or restrict the primary web app
2. Wait for Traffic Manager health probes to mark the endpoint degraded
3. Query the Traffic Manager DNS name again
4. Confirm clients are routed to the secondary app

Example:

```bash
az webapp stop \
  --resource-group multiregionweb-rg \
  --name <primary-web-app-name>
```

Restore after testing:

```bash
az webapp start \
  --resource-group multiregionweb-rg \
  --name <primary-web-app-name>
```

### 4. Verify SQL Servers
Confirm both SQL logical servers exist:

```bash
az sql server list --resource-group multiregionweb-rg --output table
```

### 5. Verify Staging Slots
If staging is enabled:

```bash
az webapp deployment slot list \
  --resource-group multiregionweb-rg \
  --name <primary-web-app-name> \
  --output table
```

## Recommended Operational Extensions

- Configure SQL failover groups for true database failover readiness
- Add Azure Front Door with WAF for global HTTP routing and protection
- Add synthetic monitoring from multiple regions
- Add deployment automation for slot-based rollout
- Add external session state or distributed cache

## Manual Failover Checklist

- Confirm secondary app health
- Confirm secondary database readiness
- Review application logs and dependency health
- Force or simulate primary outage
- Verify Traffic Manager endpoint status
- Validate end-user path through Traffic Manager DNS
- Document recovery and failback observations

## Cleanup Reminder

Delete test content, restart the primary app if stopped, and verify Traffic Manager returns to the preferred endpoint after recovery.