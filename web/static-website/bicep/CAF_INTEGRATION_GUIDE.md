# Static Website - CAF Integration Guide

> Design reference only: the `main.bicep` in this directory creates an Azure Static Web Apps host. It does not deploy the Storage/CDN/Front Door design below. Do not run the commands in this guide against that template expecting those resources.

**Status**: ✅ CAF-Compliant Architecture Ready

## Architecture Overview

This integration guide provides step-by-step instructions for deploying a secure, highly available static website following Azure Cloud Adoption Framework (CAF) best practices using Azure Storage, CDN, and Front Door.

```
Static Website Architecture (CAF-Compliant):

Global Layer:
├─ Azure Front Door (DDoS protection, WAF, global routing)
│  ├─ Route traffic to CDN endpoints
│  ├─ SSL/TLS termination
│  └─ Geographic failover

CDN Layer:
├─ Azure CDN (Microsoft or Akamai)
│  ├─ Content caching at edge
│  ├─ Compression policies
│  ├─ Query string caching
│  └─ Cache purge capabilities

Origin Layer:
├─ Azure Storage Account (GPv2)
│  ├─ Static Website endpoint
│  ├─ GRS/GZRS replication
│  ├─ Soft delete enabled
│  ├─ Version control enabled
│  └─ Private endpoint (optional)

Security Layer:
├─ Key Vault (SSL certificates)
├─ WAF policies (DDoS, geo-blocking)
├─ CORS configuration
├─ Encryption at rest
└─ Azure AD authentication (optional)

Monitoring:
├─ Application Insights
├─ CDN diagnostics
├─ Storage metrics
└─ Log Analytics workspace
```

## Modules Integrated

### 1. Network Security Module
- Front Door with WAF enabled
- DDoS protection (Standard/Premium)
- HTTPS enforcement
- Custom domains with managed certificates

### 2. Storage Security
- Encryption at rest (Azure-managed keys)
- Soft delete (7-90 days retention)
- Version control for rollback
- Shared Access Signatures (SAS) for temporary access
- Private endpoints (optional for enhanced security)

### 3. Monitoring & Compliance
- CDN metrics and diagnostics
- Application Insights for user behavior
- WAF logs for security auditing
- Storage account audit logging

## Prerequisites

```bash
# Required Azure CLI version
az --version  # 2.40+

# Required permissions
# - Storage Account Contributor
# - CDN Profile Contributor
# - Front Door Contributor
# - Network Contributor

# Optional: Custom domain with DNS management rights
```

## Deployment Steps

### Step 1: Create Resource Group

```bash
az group create \
  --name rg-staticweb-prod-eastus \
  --location eastus
```

### Step 2: Deploy with Bicep

```bash
az deployment group create \
  --resource-group rg-staticweb-prod-eastus \
  --template-file bicep/main.bicep \
  --parameters \
    projectName="staticweb" \
    environment="prod" \
    location="eastus" \
    storageReplicationType="GZRS" \
    enableCDN=true \
    enableFrontDoor=true \
    enableWAF=true \
    customDomain="www.example.com" \
    enableSoftDelete=true \
    enableVersioning=true
```

### Step 3: Configure Static Website

```bash
# Enable static website hosting
az storage blob service-properties update \
  --account-name <storage-account-name> \
  --static-website \
  --index-document index.html \
  --404-document 404.html

# Upload content
az storage blob upload-batch \
  --account-name <storage-account-name> \
  --destination '$web' \
  --source ./website/
```

### Step 4: Configure CDN

```bash
# Create CDN endpoint
az cdn endpoint create \
  --name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus \
  --origin <storage-account>.z5.web.core.windows.net \
  --origin-host-header <storage-account>.z5.web.core.windows.net

# Enable compression
az cdn endpoint rule add \
  --name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus \
  --order 1 \
  --action-name "ModifyResponseHeader" \
  --header-action Append \
  --header-name "Content-Encoding" \
  --header-value "gzip"
```

### Step 5: Configure Front Door

```bash
# Create Front Door with WAF
az network front-door create \
  --name fd-staticweb \
  --resource-group rg-staticweb-prod-eastus \
  --backend-address <cdn-endpoint>.azureedge.net \
  --backend-host-header <cdn-endpoint>.azureedge.net

# Add WAF policy
az network front-door waf-policy create \
  --name waf-staticweb \
  --resource-group rg-staticweb-prod-eastus \
  --mode Prevention
```

### Step 6: Configure Custom Domain

```bash
# Add custom domain to CDN
az cdn custom-domain create \
  --name www.example.com \
  --endpoint-name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus \
  --hostname www.example.com

# Enable HTTPS (auto-provisioned)
az cdn custom-domain enable-https \
  --name www.example.com \
  --endpoint-name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus
```

## Configuration Examples

### CORS Configuration

```bash
az storage cors add \
  --account-name <storage-account-name> \
  --origins "*" \
  --methods GET OPTIONS \
  --max-age 3600 \
  --exposed-headers "*" \
  --allowed-headers "*"
```

### Cache Rules

```bash
# Cache HTML files for 1 day
az cdn endpoint rule add \
  --name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus \
  --order 1 \
  --match-condition "file-extension" \
  --match-values html \
  --action-name "SetCacheBehavior" \
  --cache-behavior "Override" \
  --cache-duration "1:0:0"
```

## Cost Analysis

### Per Month Estimate (100 GB stored, 10 TB bandwidth)

**Storage Account (GPv2 - GZRS)**
- Data stored: 100 GB = $10/month
- Write operations: ~10,000 = minimal
- Read operations: ~1M = $1/month
- **Total Storage**: ~$11/month

**CDN (Standard Microsoft)**
- Outbound bandwidth: 10 TB = $30-50/month
- HTTP requests: free
- **Total CDN**: ~$30-50/month

**Front Door (Standard)**
- Routing unit: ~$0.60/month
- Data processed: ~$0.01/GB = $100/month (10TB)
- **Total Front Door**: ~$100/month

**WAF (Front Door)**
- Policy: $10/month
- Rules: included
- **Total WAF**: $10/month

**Monitoring**
- Application Insights: free tier or $1-5/month
- Log Analytics: $0-30/month
- **Total Monitoring**: ~$5/month

**Monthly Total**: $156-206/month

## CAF Compliance Checklist

- [x] **Security**
  - WAF enabled on Front Door
  - DDoS protection (Standard/Premium)
  - HTTPS/TLS enforcement
  - Encryption at rest
  - Managed identity where applicable
  - Storage soft delete enabled

- [x] **Reliability**
  - GRS/GZRS replication for failover
  - CDN for global distribution
  - Version control for rollback
  - Multi-region edge caching

- [x] **Operational Excellence**
  - IaC (Bicep) for reproducible deployments
  - Diagnostics and monitoring enabled
  - CDN analytics and health probes
  - Automated HTTPS certificate management

- [x] **Cost Optimization**
  - Compression enabled
  - Intelligent caching policies
  - Resource tagging for cost tracking
  - Pay-as-you-go CDN model

- [x] **Performance Efficiency**
  - CDN edge locations globally
  - Fast caching rules
  - Query string caching optimization
  - Minification and asset optimization

## Post-Deployment Verification

```bash
# Check storage static website
curl https://<storage-account>.z5.web.core.windows.net/

# Check CDN endpoint
curl -I https://<cdn-endpoint>.azureedge.net/

# Check Front Door
curl -I https://fd-staticweb.azurefd.net/
```

## Troubleshooting

### Issue: Static Website Not Accessible

```bash
# Check storage account configuration
az storage blob service-properties show \
  --account-name <storage-account-name>
```

### Issue: CDN Cache Issues

```bash
# Purge CDN cache
az cdn endpoint purge \
  --name <endpoint-name> \
  --profile-name <cdn-profile-name> \
  --resource-group rg-staticweb-prod-eastus \
  --content-paths "/*"
```

## Security Best Practices

1. **WAF Rules** - Enable OWASP Top 10 protection
2. **Custom Domain** - Always use HTTPS
3. **Storage Security** - Disable public access when possible
4. **DDoS Protection** - Monitor DDoS alerts

## Performance Optimization

1. **Image Optimization** - Use modern formats (WebP)
2. **Asset Minification** - Minify CSS/JS before upload
3. **Caching Strategy** - Set cache headers correctly

## References

- [Azure Storage Static Website](https://docs.microsoft.com/en-us/azure/storage/blobs/storage-blob-static-website)
- [Azure CDN Documentation](https://docs.microsoft.com/en-us/azure/cdn/)
- [Azure Front Door Documentation](https://docs.microsoft.com/en-us/azure/frontdoor/)
- [CAF Best Practices](https://docs.microsoft.com/en-us/azure/cloud-adoption-framework/)
