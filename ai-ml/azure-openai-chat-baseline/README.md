# Azure OpenAI Chat Baseline Architecture

Terraform provisions the model deployments. The Bicep entry creates a resource group. The model parameters in the Bicep sample document the intended workload and do not create a billable model. [Deployment scope](bicep/README.md) · [Current model review](../MODEL_INVENTORY.md)

## Summary
This implementation provides a baseline architecture for building enterprise-grade chat applications using Azure OpenAI Service. It demonstrates best practices for deploying a secure, scalable, and production-ready conversational AI solution with retrieval-augmented generation (RAG) capabilities.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-openai-e2e-chat
- Source Status: Implemented

## Classification
- Category: ai-ml
- Implementation Status: in-progress
- Solution Slug: `azure-openai-chat-baseline`

## Architecture Overview
This solution implements an end-to-end chat application using Azure OpenAI Service with GPT models. It includes Azure Cognitive Search for implementing the RAG pattern, Cosmos DB for chat history persistence, App Service for hosting the web interface, and comprehensive security through managed identities and private endpoints.

## Key Features
- **Azure OpenAI Service**: GPT-4o and GPT-4o-mini models for chat completions (gpt-4o replaces gpt-4 0613; gpt-4o-mini replaces gpt-35-turbo)
- **Retrieval Augmented Generation (RAG)**: Azure Cognitive Search for grounding responses
- **Chat History**: Cosmos DB for persistent conversation storage
- **Web Interface**: App Service hosting a responsive chat UI
- **Security**: Managed identities, private endpoints, Key Vault integration
- **Monitoring**: Application Insights for telemetry and performance tracking
- **Scalability**: Auto-scaling for App Service and Cosmos DB
- **Content Safety**: Azure Content Safety for responsible AI

## Deployed Azure Resources
- **Azure OpenAI Service**: Cognitive Services account with GPT deployments
- **Azure Cognitive Search**: Search service with vector search capabilities
- **Azure Cosmos DB**: NoSQL database for chat history (SQL API)
- **Azure App Service**: Web app hosting (Linux with Python runtime)
- **Azure App Service Plan**: Hosting infrastructure
- **Azure Key Vault**: Secrets and API key management
- **Application Insights**: Application performance monitoring
- **Log Analytics Workspace**: Centralized logging
- **Storage Account**: Document storage for RAG indexing
- **Azure Content Safety**: Content moderation service (optional)
- **Virtual Network**: Network isolation (optional)
- **Private Endpoints**: Secure connectivity (optional)

## Prerequisites
- Azure subscription with appropriate permissions
- Azure OpenAI Service access (requires application approval)
- Terraform >= 1.0 or Azure CLI with Bicep
- Python 3.9+ (for example application)
- Azure CLI installed and configured

## Architecture Components

### Azure OpenAI Service
- **Purpose**: Provides GPT models for chat completions
- **Models**: gpt-4o (2024-11-20) and text-embedding-3-large (1)
- **Deployments**: Separate deployments for chat and embeddings
- **Configuration**: Token limits, temperature, top-p settings
- **Access**: Managed identity authentication

### Azure Cognitive Search
- **Purpose**: Implements RAG pattern for grounded responses
- **Features**: Vector search, semantic ranking, custom analyzers
- **Indexing**: Automated document ingestion from Storage Account
- **Integration**: Connected to OpenAI for embeddings generation

### Cosmos DB
- **Purpose**: Stores chat history and user sessions
- **API**: SQL API (Core)
- **Consistency**: Session consistency for chat continuity
- **Partitioning**: Partitioned by user ID or session ID
- **TTL**: Configurable time-to-live for data retention

### App Service
- **Purpose**: Hosts the chat web application
- **Runtime**: Python 3.11 on Linux
- **Framework**: Flask or FastAPI
- **Features**: Auto-scaling, deployment slots, custom domains
- **Authentication**: Azure AD integration (optional)

### Security Components
- **Managed Identities**: System-assigned identities for all services
- **Key Vault**: Stores API keys and connection strings
- **Private Endpoints**: Secure connectivity within VNet
- **Network Security Groups**: Traffic filtering and isolation
- **RBAC**: Role-based access control for all resources

## Configuration Options

### Terraform Variables
- `project_name`: Base name for all resources
- `environment`: Environment name (dev, staging, prod)
- `location`: Azure region for deployment
- `openai_sku`: OpenAI service SKU (S0)
- `openai_model_deployments`: List of model deployments
- `search_sku`: Cognitive Search SKU (basic, standard, storage_optimized)
- `cosmos_db_throughput`: Cosmos DB RU/s (400-1000000)
- `app_service_sku`: App Service plan SKU
- `enable_content_safety`: Enable Azure Content Safety
- `enable_private_endpoints`: Enable private endpoint connectivity
- `enable_vnet_integration`: Enable VNet integration

### Model Deployments
Configure which OpenAI models to deploy (use retained regional deployment names; check the model inventory for new projects):
```hcl
# Existing regional deployment defaults
gpt_model_name          = "gpt-4o"           # replaces gpt-4 0613
gpt_model_version       = "2024-11-20"
embedding_model_name    = "text-embedding-3-large"  # replaces text-embedding-ada-002
embedding_model_version = "1"

# Cost-optimized alternative
# gpt_model_name    = "gpt-4o-mini"
# gpt_model_version = "2024-07-18"
```

| Current Model | Replaces | Notes |
|--------------|---------|-------|
| `gpt-4o` | `gpt-4 0613` | Better, faster, cheaper |
| `gpt-4o-mini` | `gpt-35-turbo` | Cost-optimized |
| `text-embedding-3-large` | `text-embedding-ada-002` | Higher accuracy, lower cost |

## Security Considerations

### Identity and Access Management
- **Managed Identities**: All services use system-assigned managed identities
- **RBAC Roles**: Least-privilege access with specific role assignments
- **Azure AD Integration**: Optional user authentication for the web app
- **API Key Rotation**: Automated rotation through Key Vault

### Network Security
- **Private Endpoints**: Isolate services within VNet
- **Network Security Groups**: Control inbound/outbound traffic
- **Service Endpoints**: Secure connectivity to Azure services
- **Application Gateway**: Optional WAF protection

### Data Protection
- **Encryption at Rest**: All data encrypted using Azure-managed keys
- **Encryption in Transit**: TLS 1.2+ for all connections
- **Key Vault**: Centralized secrets management
- **Data Residency**: Deploy in specific regions for compliance

### Responsible AI
- **Content Safety**: Filter harmful content in prompts and responses
- **Rate Limiting**: Prevent abuse with throttling
- **Audit Logging**: Track all API calls and user interactions
- **Prompt Engineering**: Implement system messages for safe responses

## Cost Considerations

### Azure OpenAI Service Costs
- **GPT-4**: ~$0.03-0.06 per 1K tokens (varies by region)
- **GPT-3.5-turbo**: ~$0.0015-0.002 per 1K tokens
- **Embeddings**: ~$0.0001 per 1K tokens
- **Estimate**: $100-500/month for moderate usage

### Supporting Services Costs (Monthly Estimates)
- **Cognitive Search (Basic)**: ~$75/month
- **Cognitive Search (Standard)**: ~$250/month
- **Cosmos DB (400 RU/s)**: ~$24/month
- **Cosmos DB (1000 RU/s)**: ~$60/month
- **App Service (B1)**: ~$13/month
- **App Service (P1v2)**: ~$73/month
- **Application Insights**: ~$2-10/month
- **Key Vault**: ~$0.03 per 10K operations
- **Storage Account**: ~$1-5/month
- **Content Safety**: ~$1 per 1K text records

### Cost Optimization
- Use GPT-3.5-turbo for most queries, GPT-4 for complex tasks
- Implement caching for common queries
- Use Cosmos DB autoscale for variable workloads
- Enable App Service auto-scaling based on demand
- Set token limits to prevent excessive usage
- Implement user quotas and rate limiting
- Use reserved capacity for predictable workloads

## Operational Considerations

### Deployment Strategy
- **Infrastructure First**: Deploy Azure resources before application
- **Model Deployment**: Deploy OpenAI models after service creation
- **Index Creation**: Create and populate search indexes
- **Application Deployment**: Deploy web app with configuration
- **Testing**: Validate end-to-end functionality

### Monitoring and Alerting
- **Application Insights**: Track request rates, response times, failures
- **OpenAI Metrics**: Monitor token usage, latency, throttling
- **Search Metrics**: Track query performance and index size
- **Cosmos DB Metrics**: Monitor RU consumption and throttling
- **Custom Dashboards**: Create unified monitoring views
- **Alert Rules**: Set up alerts for critical metrics

### Backup and Recovery
- **Cosmos DB**: Continuous backup with point-in-time restore
- **Search Indexes**: Regular snapshots and re-indexing capability
- **Application Code**: Version control and CI/CD pipelines
- **Configuration**: Store in Key Vault and version control
- **Disaster Recovery**: Multi-region deployment for critical workloads

### Scaling Considerations
- **OpenAI**: Increase model capacity (TPM) as needed
- **Search**: Scale up SKU for more QPS and storage
- **Cosmos DB**: Use autoscale or increase provisioned throughput
- **App Service**: Enable auto-scaling rules
- **Caching**: Implement Redis Cache for frequent queries

## Known Gaps
- Azure OpenAI Service requires application approval
- Private endpoints require VNet configuration (not included in basic setup)
- Multi-region deployment requires additional configuration
- Custom domain and SSL certificate setup not automated
- Advanced prompt engineering and fine-tuning not included
- User authentication and authorization require additional setup

## Next Steps
1. Apply for Azure OpenAI Service access if not already approved
2. Deploy the workload using Terraform. The Bicep entry point creates its resource group only.
3. Configure OpenAI model deployments
4. Create and populate Cognitive Search indexes
5. Deploy the example chat application
6. Configure monitoring and alerting
7. Implement user authentication (optional)
8. Set up CI/CD pipelines for application updates
9. Conduct security review and penetration testing
10. Implement responsible AI guidelines and content filtering

## Related Patterns
- [Basic Web Application on Azure](../../web/basic-web-application/)
- [Serverless API with Azure Functions](../../integration/serverless-api/)
- [Data Lake with Azure Data Lake Storage](../../data/data-lake-with-azure-data-lake-storage/)

## Additional Resources
- [Azure OpenAI Service Documentation](https://learn.microsoft.com/en-us/azure/cognitive-services/openai/)
- [Azure Cognitive Search Documentation](https://learn.microsoft.com/en-us/azure/search/)
- [Cosmos DB Documentation](https://learn.microsoft.com/en-us/azure/cosmos-db/)
- [Responsible AI Principles](https://www.microsoft.com/en-us/ai/responsible-ai)
- [OpenAI Best Practices](https://platform.openai.com/docs/guides/production-best-practices)