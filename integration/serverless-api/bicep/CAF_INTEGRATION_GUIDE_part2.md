> Historical design notes. The [current Bicep deployment guide](README.md) covers the .NET 11 Flex Consumption template, its parameters and the supported publishing steps.

tainer = database.container(containerId);

    if (req.method === "GET") {
      const { resources: items } = await container.items
        .query(`SELECT * FROM c WHERE c.tenantId = "${req.query.tenantId}"`)
        .fetchAll();
      context.res = { body: items };
    } else if (req.method === "POST") {
      const { resource } = await container.items.create(req.body);
      context.res = { status: 201, body: resource };
    }
  } catch (error) {
    context.log("Error:", error);
    context.res = {
      status: 500,
      body: { error: "Internal Server Error" }
    };
  }
};
```

## Cost Analysis

### Per Month Estimate (100 requests/second, 1TB data)

**Functions (Premium Plan - P1v2)**
- Plan cost: $74.40/month
- ~2.6B executions/month @ $0.20/1M: $520/month
- **Total Functions**: ~$594/month

**API Management (Developer Tier)**
- Plan cost: $40/month
- **Total APIM**: $40/month

**Cosmos DB (Autoscale 400-4000 RU/s)**
- Average 2000 RU/s @ $0.012/RU/hour: ~$1,000/month
- Multi-region replication: +100% = $2,000/month
- **Total Cosmos DB**: ~$2,000/month

**Storage (Function state, backups)**
- Storage account: ~$10/month

**Monitoring (Application Insights)**
- Data ingestion: ~$20-50/month

**Monthly Total**: ~$2,700/month

### Cost Optimization Tips

1. **Function Plan Selection**
   - Consumption: Cheaper for low volume
   - Premium: Better for consistent load
   - Evaluate based on actual usage

2. **Cosmos DB Optimization**
   - Start with 400 RU/s autoscale
   - Monitor and adjust based on metrics
   - Use partition keys effectively
   - Archive old data to reduce storage

3. **API Management Tier**
   - Developer: Dev/test only
   - Standard: Production workloads
   - Premium: Multi-region deployment

## CAF Compliance Checklist

- [x] **Security**
  - Managed identity for service-to-service auth
  - Key Vault for secrets management
  - Private endpoints for data layer
  - VNet integration for network isolation
  - Encryption at rest and in transit
  - API authentication (OAuth/JWT)

- [x] **Reliability**
  - Multi-region Cosmos DB with failover
  - API Management for resilience
  - Autoscaling for load handling
  - Point-in-time restore capability
  - Async processing with queues

- [x] **Operational Excellence**
  - IaC (Bicep) for reproducible deployments
  - Comprehensive monitoring (App Insights)
  - Structured logging (Log Analytics)
  - API versioning and documentation
  - Automated security scanning

- [x] **Cost Optimization**
  - Consumption/Premium plan selection
  - Cosmos DB autoscaling
  - Caching policies in APIM
  - Resource tagging for cost tracking
  - Reserved capacity options

- [x] **Performance Efficiency**
  - Global distribution with Cosmos DB
  - API caching strategies
  - Async processing for long operations
  - Request queuing and throttling
  - Connection pooling

## Post-Deployment

### Verification

```bash
# Test Function App
curl -X GET https://func-serverlessapi-prod.azurewebsites.net/api/health

# Test via API Management
curl -X GET https://apim-serverlessapi-prod.azure-api.net/api/v1/items \
  -H "Ocp-Apim-Subscription-Key: <key>"

# Verify Cosmos DB connectivity
az cosmosdb sql container list \
  --account-name cosmos-serverlessapi-prod \
  --database-name serverlessdb \
  --resource-group rg-serverlessapi-prod-eastus
```

### Monitoring Setup

```bash
# View Application Insights metrics
az monitor app-insights metrics show \
  --resource-group rg-serverlessapi-prod-eastus \
  --app func-serverlessapi-prod \
  --metric "functionExecutionCount"

# Query log analytics
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "requests | where cloud_RoleName == 'func-serverlessapi-prod' | summarize count() by resultCode"
```

## Troubleshooting

### Issue: Function Can't Connect to Cosmos DB

**Check Key Vault access:**
```bash
az keyvault secret show \
  --vault-name kv-serverlessapi-prod \
  --name CosmosDbConnectionString
```

**Verify managed identity permissions:**
```bash
az keyvault get-policy \
  --vault-name kv-serverlessapi-prod
```

### Issue: API Management Rate Limiting

**View APIM logs:**
```bash
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "AzureDiagnostics | where ResourceType == 'APIM'"
```

### Issue: High Cosmos DB Costs

```bash
# Review RU consumption
az cosmosdb sql container throughput show \
  --account-name cosmos-serverlessapi-prod \
  --database-name serverlessdb \
  --name items \
  --resource-group rg-serverlessapi-prod-eastus

# Check slow queries
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "AzureDiagnostics | where ResourceType == 'COSMOSDB' | where Category == 'DataPlaneRequests'"
```

## Security Best Practices

1. **API Authentication**
   - Require API keys or OAuth tokens
   - Implement role-based access (RBAC)
   - Use API versions for backward compatibility

2. **Data Protection**
   - Enable encryption at rest with customer keys
   - Use private endpoints for Cosmos DB
   - Enable audit logging for all operations

3. **Application Security**
   - Input validation on all endpoints
   - Output encoding for API responses
   - Rate limiting to prevent abuse
   - CORS configuration for web access

4. **Infrastructure Security**
   - VNet integration for Functions
   - NSGs for network segmentation
   - Private endpoints for PaaS services
   - Managed identities instead of keys

## Performance Optimization

1. **Function Performance**
   - Reuse SDK clients (CosmosClient)
   - Implement connection pooling
   - Use async/await patterns
   - Monitor cold start times

2. **Cosmos DB Performance**
   - Choose correct partition key
   - Monitor RU consumption
   - Implement pagination for large result sets
   - Use point reads when possible

3. **API Management**
   - Enable caching for GET requests
   - Use compression policies
   - Implement request/response transformation
   - Monitor backend response times

## References

- [Azure Functions Documentation](https://docs.microsoft.com/en-us/azure/azure-functions/)
- [API Management Best Practices](https://docs.microsoft.com/en-us/azure/api-management/api-management-best-practices)
- [Cosmos DB SQL API](https://docs.microsoft.com/en-us/azure/cosmos-db/sql/)
- [Managed Identity with Functions](https://docs.microsoft.com/en-us/azure/app-service/overview-managed-identity)
- [CAF Best Practices](https://docs.microsoft.com/en-us/azure/cloud-adoption-framework/)
