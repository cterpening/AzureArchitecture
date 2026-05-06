# API Gateway with Azure Application Gateway

## Summary
This implementation provides an API gateway pattern using Azure Application Gateway as the entry point for microservices and backend APIs. It includes SSL termination, URL-based routing, Web Application Firewall (WAF), and integration with Azure API Management for comprehensive API lifecycle management.

## Source
- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway
- Source Status: Implemented

## Classification
- Category: integration
- Implementation Status: implemented
- Solution Slug: `api-gateway-application-gateway`

## Architecture Overview
The API gateway pattern using Azure Application Gateway provides a single entry point for client requests to backend microservices or APIs. Application Gateway operates at Layer 7 (HTTP/HTTPS) and provides intelligent routing, SSL offloading, and WAF capabilities. When combined with Azure API Management, it delivers a full API management platform with developer portal, policy enforcement, and analytics.

## Key Features
- **Layer 7 Load Balancing**: URL-based routing to multiple backend pools
- **SSL/TLS Termination**: Certificate management with Key Vault integration
- **Web Application Firewall (WAF)**: OWASP rule sets for protection against common threats
- **Auto-scaling**: Dynamic scaling based on traffic load
- **Health Probes**: Custom health checks for backend services
- **API Management Integration**: Optional APIM backend for full API lifecycle management
- **Private Backend**: Backend services isolated in a virtual network
- **Multi-zone**: Availability zone support for high availability

## Deployed Azure Resources

### Core Resources
- **Azure Application Gateway**: Layer 7 load balancer and WAF
- **Azure API Management**: API lifecycle management (optional)
- **Virtual Network**: Isolated network with dedicated subnets
- **Public IP Address**: Frontend IP for Application Gateway
- **Key Vault**: SSL certificate and secret storage
- **Log Analytics Workspace**: Centralized logging and monitoring
- **Managed Identity**: Secure access to Key Vault certificates

### Supporting Resources
- **Network Security Groups**: Subnet-level traffic control
- **Application Insights**: Application performance monitoring
- **User-Assigned Managed Identity**: Key Vault certificate access

## Prerequisites
- Azure subscription with appropriate permissions
- Azure CLI (version 2.50.0 or later)
- Terraform (version 1.5.0 or later) OR Azure Bicep CLI
- SSL certificate (self-signed or CA-issued) for HTTPS listeners
- Backend services/APIs to route traffic to

## Architecture Components

### Application Gateway
- **SKU**: WAF_v2 (recommended for production)
- **Tier**: WAF_v2 with auto-scaling (min 1, max 10 instances)
- **Frontend**: Public IP with HTTP and HTTPS listeners
- **Backend Pools**: Configurable pools for different microservices
- **Routing Rules**: Path-based and host-based routing
- **WAF Policy**: OWASP 3.2 rules with custom rules support

### Network Architecture
- **VNet**: Dedicated virtual network for gateway resources
- **App Gateway Subnet**: /24 minimum, dedicated for Application Gateway
- **Backend Subnet**: /24 for backend services
- **APIM Subnet**: /29 minimum for API Management (if enabled)

### Security
- **WAF Mode**: Prevention mode for production
- **SSL Policy**: AppGwSslPolicy20220101S (TLS 1.2/1.3)
- **Managed Identity**: System-assigned for Key Vault access
- **NSG Rules**: Restricted to required ports only
- **Private Backend**: Backend services not directly internet-accessible

### Monitoring
- **Access Logs**: All requests logged to Log Analytics
- **Performance Logs**: Latency and throughput metrics
- **Firewall Logs**: WAF rule matches and blocks
- **Metrics**: Request count, latency, failed requests, WAF stats

## Configuration Options

### Terraform Variables
Key configuration parameters in `variables.tf`:

```hcl
project_name              # Project name for resource naming
environment               # Environment (dev, staging, prod)
location                  # Azure region
skу_name                  # Application Gateway SKU (Standard_v2, WAF_v2)
enable_waf                # Enable Web Application Firewall
waf_mode                  # WAF mode (Detection, Prevention)
enable_autoscaling        # Enable auto-scaling
autoscale_min_capacity    # Minimum instances
autoscale_max_capacity    # Maximum instances
backend_pools             # Backend pool definitions
routing_rules             # URL routing rules
enable_apim               # Enable API Management integration
apim_sku_name             # API Management SKU
```

### Bicep Parameters
Equivalent parameters in `bicep/parameters.example.json`.

## Deployment Instructions

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd integration/api-gateway-application-gateway
   terraform init
   ```

2. **Configure Variables**:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

3. **Plan Deployment**:
   ```bash
   terraform plan -out=tfplan
   ```

4. **Apply Configuration**:
   ```bash
   terraform apply tfplan
   ```

### Using Bicep

See [bicep/README.md](bicep/README.md) for Bicep-specific deployment instructions.

## Security Considerations

### WAF Configuration
- Use Prevention mode in production (Detection mode for initial testing)
- Review and tune WAF rules to reduce false positives
- Add custom rules for application-specific threats
- Enable bot protection rules
- Monitor WAF logs regularly

### SSL/TLS
- Use Key Vault for certificate management
- Enable end-to-end SSL for sensitive backends
- Configure minimum TLS 1.2 policy
- Rotate certificates before expiry
- Use managed certificates where possible

### Network Security
- Restrict backend services to Application Gateway subnet
- Use NSGs to allow only required ports
- Enable DDoS Standard protection for production
- Use Private Endpoints for PaaS backends
- Implement IP allow-listing for management access

### Identity and Access
- Use managed identities for Key Vault access
- Apply least privilege RBAC
- Enable Azure AD authentication on APIM (if used)
- Rotate API keys and subscription keys regularly

## Cost Considerations

### Application Gateway Costs
- **WAF_v2**: Fixed capacity unit price + variable capacity units
  - Fixed: ~$0.246/hour per gateway
  - Variable: ~$0.008/hour per capacity unit
- **Standard_v2**: Lower cost without WAF features
- **Data Processing**: ~$0.008/GB processed

### API Management Costs (if enabled)
- **Developer**: ~$50/month (non-production only)
- **Basic**: ~$150/month
- **Standard**: ~$750/month
- **Premium**: ~$3,800/month

### Supporting Resources
- **Public IP**: Standard SKU ~$3.65/month
- **Key Vault**: ~$0.03/10,000 operations
- **Log Analytics**: ~$2.30/GB ingested

**Estimated Monthly Cost**: $200-500+ (WAF_v2 without APIM), $350-1,000+ (with APIM Standard)

### Cost Optimization Tips
- Use auto-scaling to match capacity to demand
- Start with Standard_v2 and upgrade to WAF_v2 when needed
- Use Developer SKU for APIM in non-production environments
- Monitor capacity unit usage and right-size
- Use reserved capacity for predictable workloads

## Operational Considerations

### Deployment
- Application Gateway deployments take 5-10 minutes
- Certificate changes require a full redeployment
- Backend pool changes apply immediately
- WAF rule changes apply within minutes

### Monitoring and Alerting
- Alert on: high latency (>2s), error rate (>5%), WAF blocks
- Monitor capacity unit utilization
- Track backend health probe failures
- Review WAF logs for false positives

### Scaling
- Auto-scaling responds to traffic within 2-3 minutes
- Set minimum instances >= 2 for production
- Monitor capacity unit consumption
- Plan for cold-start latency with auto-scaling

### Troubleshooting
- Use Application Gateway Access logs for request tracing
- Check backend health probes in Azure Portal
- Review WAF logs for blocked legitimate traffic
- Use Connection Draining for zero-downtime backend updates

## Known Gaps

### Current Limitations
- No mutual TLS (mTLS) configuration
- No advanced WAF custom rule examples
- No multi-region active-active configuration
- No Private Link integration for backends
- No Azure Front Door integration example

### Not Included
- Application-specific backend configurations
- Certificate automation (Let's Encrypt)
- Custom WAF rule sets
- Advanced APIM policies
- CI/CD pipeline integration

## Next Steps

### Enhancements
1. Add Azure Front Door for global load balancing
2. Implement Private Link for backend services
3. Add mutual TLS configuration
4. Create custom WAF rules examples
5. Add certificate automation with Key Vault
6. Implement APIM developer portal customization
7. Add multi-region active-passive configuration

### Re