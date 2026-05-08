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
- **Azure API Management**: API lifecycle management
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
- **Tier**: WAF_v2 with auto-scaling (min 1, max 32 instances)
- **Frontend**: Public IP with HTTP and HTTPS listeners
- **Backend Pools**: Configurable pools for different microservices
- **Routing Rules**: Path-based and host-based routing
- **WAF Policy**: OWASP 3.2 rules with custom rules support

### Network Architecture
- **VNet**: Dedicated virtual network for gateway resources
- **App Gateway Subnet**: /24 minimum, dedicated for Application Gateway
- **Backend Subnet**: /24 for backend services
- **APIM Subnet**: /29 minimum for API Management

### Security
- **WAF Mode**: Prevention mode for production, Detection mode for testing
- **SSL Policy**: TLS 1.2 minimum
- **Managed Identity**: User-assigned for Key Vault access
- **NSG Rules**: Restricted to required ports only
- **Private Backend**: Backend services not directly internet-accessible

### Monitoring
- **Access Logs**: All requests logged to Log Analytics
- **Performance Logs**: Latency and throughput metrics
- **Firewall Logs**: WAF rule matches and blocks
- **Metrics**: Request count, latency, failed requests, WAF statistics

## Configuration Variables

### Terraform Variables
Key configuration parameters in `variables.tf`:

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `resource_group_name` | string | required | Name of the resource group |
| `location` | string | "East US" | Azure region for resources |
| `environment` | string | "dev" | Environment (dev, staging, prod) |
| `project_name` | string | "api-gateway" | Project name for resource naming |
| `app_gateway_sku_name` | string | "WAF_v2" | Application Gateway SKU |
| `app_gateway_capacity` | number | 2 | Number of instances (1-32) |
| `apim_sku_name` | string | "Developer" | API Management SKU (Developer, Standard, Premium) |
| `apim_publisher_name` | string | "API Publisher" | APIM publisher name |
| `apim_publisher_email` | string | "admin@contoso.com" | APIM publisher email |
| `vnet_address_space` | list(string) | ["10.0.0.0/16"] | Virtual Network address space |
| `app_gateway_subnet_cidr` | string | "10.0.1.0/24" | Application Gateway subnet |
| `apim_subnet_cidr` | string | "10.0.2.0/24" | API Management subnet |
| `backend_subnet_cidr` | string | "10.0.3.0/24" | Backend services subnet |
| `waf_mode` | string | "Prevention" | WAF mode (Detection, Prevention) |
| `log_retention_days` | number | 30 | Log retention period (30-730 days) |
| `tags` | map(string) | {} | Additional tags for resources |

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

3. **Validate Configuration**:
   ```bash
   terraform fmt
   terraform validate
   ```

4. **Plan Deployment**:
   ```bash
   terraform plan -out=tfplan
   ```

5. **Apply Configuration**:
   ```bash
   terraform apply tfplan
   ```

### Using Bicep

See [bicep/README.md](bicep/README.md) for Bicep-specific deployment instructions.

## Backend Integration

### Adding Backend Pools

```hcl
# Add to backends backend_address_pool configuration
backend_address_pool {
  name  = "microservice-pool"
  fqdns = ["api1.contoso.com", "api2.contoso.com"]
}
```

### Adding URL Path Rules

```hcl
request_routing_rule {
  name                   = "path-based-rule"
  rule_type              = "PathBasedRouting"
  http_listener_name     = "https-listener"
  url_path_map_name      = "path-map"
  backend_address_pool_name  = "microservice-pool"
  backend_http_settings_name = "microservice-settings"
}
```

### Configuring APIM APIs

1. Import API from OpenAPI specification
2. Configure API backends
3. Add policies for rate limiting, authentication
4. Publish API to developer portal

## Security Considerations

### WAF Configuration
- Use Prevention mode in production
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
- Enable Azure AD authentication on APIM
- Rotate API keys and subscription keys regularly
- Use managed identities instead of connection strings

## Cost Considerations

### Application Gateway Costs
- **WAF_v2**: Fixed capacity unit price + variable capacity units
  - Fixed: ~$0.246/hour per gateway
  - Variable: ~$0.008/hour per capacity unit
- **Data Processing**: ~$0.008/GB processed
- **Regional Bandwidth**: Variable by region

### API Management Costs
- **Developer**: ~$50/month (non-production only)
- **Basic**: ~$150/month
- **Standard**: ~$750/month
- **Premium**: ~$3,800/month

### Supporting Resources
- **Public IP**: Standard SKU ~$3.65/month
- **Key Vault**: ~$0.03/10,000 operations
- **Log Analytics**: ~$2.30/GB ingested
- **Application Insights**: Included in Log Analytics

**Estimated Monthly Cost**: $200-500+ (WAF_v2 without APIM), $350-1,000+ (with APIM Standard)

### Cost Optimization Tips
- Use auto-scaling to match capacity to demand
- Start with Standard_v2 and upgrade to WAF_v2 when needed
- Use Developer SKU for APIM in non-production environments
- Monitor capacity unit usage and right-size
- Use reserved capacity for predictable workloads
- Consider Azure Front Door for multi-region scenarios

## Operational Considerations

### Deployment
- Application Gateway deployments take 5-10 minutes
- APIM deployments take 20-30 minutes
- Certificate changes require Application Gateway redeployment
- Backend po