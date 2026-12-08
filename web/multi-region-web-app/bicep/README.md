# Multi-Region Web App - Bicep Deployment

This directory contains the Bicep implementation for deploying a multi-region web application pattern on Azure.

## Prerequisites

- Azure CLI with Bicep support
- Azure subscription with permissions to deploy web, monitoring, SQL, and Traffic Manager resources
- Azure AD administrator identity for SQL logical servers
- Planned globally unique naming inputs for public-facing resources

## Files

- [main.bicep](main.bicep) deploys Traffic Manager, regional App Service stacks, SQL, Key Vault and monitoring.
- [parameters.example.json](parameters.example.json) contains sample inputs to copy and customize.

## Deployment Steps

### 1. Login and Select Subscription

```bash
az login
az account set --subscription <subscription-id>
```

### 2. Create Resource Group

```bash
az group create --name multiregionweb-rg --location eastus
```

### 3. Prepare Parameters

```bash
copy parameters.example.json parameters.json
```

Update:
- Key Vault resource ID and secret name for the SQL admin password
- SQL Azure AD admin login and object ID
- Primary and secondary regions
- Traffic Manager profile and DNS names
- SKU selections and tags

### 4. Validate

```bash
az deployment group validate \
  --resource-group multiregionweb-rg \
  --template-file main.bicep \
  --parameters parameters.json
```

### 5. Preview with What-If

```bash
az deployment group what-if \
  --resource-group multiregionweb-rg \
  --template-file main.bicep \
  --parameters parameters.json
```

### 6. Deploy

```bash
az deployment group create \
  --resource-group multiregionweb-rg \
  --template-file main.bicep \
  --parameters parameters.json \
  --name multi-region-web-app-deployment
```

## Key Parameters

| Parameter | Description | Default |
|---|---|---|
| `resourcePrefix` | Prefix for resource names | `multiregionweb` |
| `primaryLocation` | Primary Azure region | `eastus` |
| `secondaryLocation` | Secondary Azure region | `westus2` |
| `trafficManagerProfileName` | Traffic Manager profile name | `tm-multiregionweb-prod` |
| `trafficManagerDnsName` | Traffic Manager DNS label | `tm-multiregionweb-prod` |
| `sqlAdminUsername` | SQL admin username | `sqladmin` |
| `sqlAdminPassword` | SQL admin password | Required |
| `sqlAadAdminLogin` | SQL Azure AD admin login | Required |
| `sqlAadAdminObjectId` | SQL Azure AD admin object ID | Required |
| `appServiceSku` | Regional App Service SKU | `S1` |
| `dotnetVersion` | Linux .NET runtime for both apps and their staging slots | `10.0` |
| `databaseSku` | SQL database SKU | `S0` |
| `enableStagingSlot` | Enable staging slots in both regions | `true` |

## Post-Deployment Checks

### Check Traffic Manager

```bash
az network traffic-manager profile show \
  --resource-group multiregionweb-rg \
  --name tm-multiregionweb-prod
```

### Check Web Apps

```bash
az webapp list --resource-group multiregionweb-rg --output table
```

### Check SQL Servers

```bash
az sql server list --resource-group multiregionweb-rg --output table
```

### Test DNS Endpoint

```bash
nslookup tm-multiregionweb-prod.trafficmanager.net
curl --fail https://<regional-app-hostname>/health
```

The application must serve the configured health path. The template does not bind a custom hostname or TLS certificate in either region, so the Traffic Manager DNS label alone is not a verified HTTPS endpoint. See [Microsoft's custom domain setup](https://learn.microsoft.com/en-us/azure/app-service/web-sites-traffic-manager-custom-domain-name).

## Offline check

From the starter root, run `python bicep/tests/validate.py` with the standalone Bicep CLI on PATH. It compiles `main.bicep` and checks the sample inputs, routing, probes, endpoints, app and slot runtimes, and staging condition. The split Bicep fragments are outside this entry point.

## Operational Notes

- Traffic Manager provides DNS-based failover, not proxy-based traffic steering
- Secondary region readiness depends on application deployment and data readiness
- Extend the architecture with SQL failover groups or geo-replication for stronger recovery posture
- Consider Azure Front Door with WAF for production-grade global HTTP routing and protection

## Cleanup

After an authorized test deployment, list the resources in the dedicated test group and verify that they all belong to that test. Use its actual name when deleting it.

```bash
az resource list --resource-group <dedicated-test-group> --output table
az group delete --name <dedicated-test-group>
```
