# API Gateway with Azure Application Gateway - Architecture

## Solution Overview

This solution implements the API Gateway pattern using Azure Application Gateway as the entry point, combined with Azure API Management for comprehensive API lifecycle management. The architecture provides a secure, scalable, and highly available platform for exposing backend microservices through a managed gateway.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           INTERNET                                       │
│                              │                                           │
│                              ↓                                           │
│                   ┌──────────────────────┐                               │
│                   │    Public IP (PIP)   │                               │
│                   │   Static IP Address  │                               │
│                   └──────────────────────┘                               │
│                              │                                           │
│                              ↓                                           │
│          ┌────────────────────────────────────────┐                     │
│          │   Azure Application Gateway (WAF v2)   │                     │
│          ├────────────────────────────────────────┤                     │
│          │ • SSL/TLS Termination                  │                     │
│          │ • Layer 7 Load Balancing               │                     │
│          │ • Web Application Firewall (OWASP 3.2) │                     │
│          │ • URL-based Routing                    │                     │
│          │ • Host-based Routing                   │                     │
│          └────────────────────────────────────────┘                     │
│                              │                                           │
│                              ↓                                           │
│          ┌────────────────────────────────────────┐                     │
│          │  Azure Virtual Network (10.0.0.0/16)   │                     │
│          │                                        │                     │
│          │  ┌──────────────────────────────────┐  │                     │
│          │  │  App Gateway Subnet (10.0.1/24)  │  │                     │
│          │  │  • NSG: Inbound 80,443,65200-    │  │                     │
│          │  │    65535                         │  │                     │
│          │  │  • Application Gateway Instance  │  │                     │
│          │  └──────────────────────────────────┘  │                     │
│          │                  │                     │                     │
│          │                  ↓                     │                     │
│          │  ┌──────────────────────────────────┐  │                     │
│          │  │   APIM Subnet (10.0.2/24)        │  │                     │
│          │  │  • NSG: Inbound 443 from AppGW,  │  │                     │
│          │  │    Backend subnet                │  │                     │
│          │  │  ┌────────────────────────────┐  │  │                     │
│          │  │  │ API Management (Internal)  │  │  │                     │
│          │  │  │ • Developer/Standard/Premium│  │  │                     │
│          │  │  │ • Internal VNet Integration │  │  │                     │
│          │  │  │ • Managed Identity Access  │  │  │                     │
│          │  │  └────────────────────────────┘  │  │                     │
│          │  └──────────────────────────────────┘  │                     │
│          │                  │                     │                     │
│          │                  ↓                     │                     │
│          │  ┌──────────────────────────────────┐  │                     │
│          │  │  Backend Subnet (10.0.3/24)      │  │                     │
│          │  │  • Backend services/APIs         │  │                     │
│          │  │  • Private endpoints             │  │                     │
│          │  │  • App Service, Functions, etc   │  │                     │
│          │  └──────────────────────────────────┘  │                     │
│          └────────────────────────────────────────┘                     │
│                              │                                           │
└──────────────────────────────┼───────────────────────────────────────────┘
                               │
                               ↓
       ┌───────────────────────────────────────────────┐
       │         Supporting Services (Azure)           │
       ├───────────────────────────────────────────────┤
       │ • Key Vault (Certificates & Secrets)          │
       │ • Log Analytics Workspace (Monitoring)        │
       │ • Application Insights (APM)                  │
       │ • Private DNS Zone (Internal Resolution)      │
       └───────────────────────────────────────────────┘
```

## Data Flow

### Inbound Request Flow

1. **Client Request**: External client sends HTTPS request to Application Gateway public IP
2. **WAF Inspection**: Application Gateway WAF analyzes request against OWASP 3.2 rules
3. **SSL Termination**: TLS connection terminated at Application Gateway; certificate retrieved from Key Vault
4. **Routing Decision**: Based on URL path or host header, request routed to appropriate backend pool
5. **APIM Gateway**: Request reaches APIM (if configured as backend)
6. **API Policies**: APIM applies policies (authentication, rate limiting, transformation)
7. **Backend Service**: Request forwarded to actual backend service in backend subnet
8. **Response Return**: Response flows back through APIM, Application Gateway, back to client

### Outbound Response Flow

1. **Backend Response**: Service responds with data
2. **Policy Application**: APIM policies applied to response
3. **Gateway Processing**: Application Gateway processes response
4. **SSL Re-encryption**: Response re-encrypted with TLS if needed
5. **Client Delivery**: Response delivered to client

## Component Details

### Azure Application Gateway

**Purpose**: Layer 7 load balancer with WAF and SSL termination

**Configuration**:
- **SKU**: WAF_v2 (includes auto-scaling and WAF)
- **Instances**: 2–32 (auto-scalable)
- **Frontend**: Public IP with HTTP (80) and HTTPS (443) listeners
- **Backend Pool**: APIM gateway URL (or direct backend services)
- **Routing Rules**: Path-based or host-based routing
- **WAF Policy**: OWASP 3.2 in Prevention mode

**Key Features**:
- Automatic scaling based on traffic
- Health probes for backend availability detection
- Connection draining for graceful shutdowns
- Custom error pages
- Multi-site hosting
- Cookie-based session affinity

**Monitoring**:
- Access logs: All HTTP requests
- Performance logs: Latency and throughput
- Firewall logs: WAF rule matches
- Metrics: Request count, bytes processed, backend health

### Azure API Management

**Purpose**: API lifecycle management and developer portal

**Configuration**:
- **SKU**: Developer (dev/test) or Standard/Premium (production)
- **VNet Mode**: Internal (accessible only via VNet/VPN)
- **Managed Identity**: User-assigned for Key Vault access
- **Backend Pool**: APIM acts as backend for Application Gateway

**Key Features**:
- OpenAPI/Swagger import and export
- Developer portal for API discovery
- Subscription and authentication management
- Policy enforcement (rate limiting, caching, auth)
- Analytics and monitoring
- Version and revision management

**Integration Points**:
- Receives traffic from Application Gateway
- Routes to actual backend services
- Applies policies to requests/responses
- Logs to Application Insights
- Accesses secrets from Key Vault

### Virtual Network and Subnets

**VNet Configuration**:
- **Address Space**: 10.0.0.0/16 (default, customizable)
- **Subnets**: Three dedicated subnets for different components

**Subnets**:

1. **Application Gateway Subnet** (10.0.1.0/24)
   - NSG allows: HTTP (80), HTTPS (443), Gateway Manager (65200–65535)
   - Gateway-only resources
   - No other services deployed here

2. **APIM Subnet** (10.0.2.0/24)
   - NSG allows: HTTPS (443) from App Gateway subnet and Backend subnet
   - API Management instance
   - Internal VNet integration
   - Service delegation for API Management

3. **Backend Subnet** (10.0.3.0/24)
   - NSG allows: Custom rules for backend services
   - Backend APIs and microservices
   - App Service, Function Apps, Containers, etc.
   - Private endpoints for PaaS services

### Security Components

**Network Security Groups (NSGs)**:
- **App Gateway NSG**: Restricts inbound to gateway-required ports
- **APIM NSG**: Restricts inbound to APIM required ports from known sources
- **Implicit deny**: All other traffic blocked

**Key Vault**:
- **Purpose**: Store SSL certificates and secrets
- **Access**: APIM and Application Gateway via managed identities
- **Policies**: Current user for management, managed identities for runtime
- **Soft Delete**: 90-day retention for accidental deletions

**Managed Identities**:
- **APIM Identity**: User-assigned, scoped to Key Vault secret access
- **RBAC Role**: Key Vault Secrets Officer
- **Benefit**: No connection strings or keys in code/config

### Monitoring and Logging

**Log Analytics Workspace**:
- **Retention**: 30 days (configurable 30–730)
- **SKU**: PerGB2018 (pay-per-use)
- **Ingestion Sources**: Application Gateway, APIM, Key Vault diagnostics

**Application Insights**:
- **Type**: Web application
- **Linked Workspace**: Connected to Log Analytics
- **APIM Integration**: APIM sends diagnostic logs to App Insights
- **Features**: Request tracing, dependency mapping, performance monitoring

**Diagnostic Settings**:
- **App Gateway**: Access logs, Performance logs, Firewall logs, Metrics
- **APIM**: Gateway logs, Management API logs, Metrics
- **Key Vault**: Audit events, Metrics

## Traffic Patterns

### Typical Request Flow (APIM Backend)

```
Client → Public IP:443 → App Gateway (SSL Termination) →
APIM (10.0.2.0/24) → Backend Service (10.0.3.0/24) → Response
```

### Direct Backend Pattern (No APIM)

```
Client → Public IP:443 → App Gateway → Backend Pool (10.0.3.0/24) → Response
```

### Multi-API Pattern

```
Client → Public IP → App Gateway → Route by path:
  ├─ /api/users  → APIM → User Service
  ├─ /api/orders → APIM → Order Service
  └─ /health     → Direct backend → Health Check Service
```

## Scalability Characteristics

### Horizontal Scaling
- **Application Gateway**: Auto-scales 2–32 instances based on traffic
- **APIM**: Premium SKU supports auto-scaling; Standard and Developer require manual scaling
- **Backend Services**: Scale independently based on load

### Vertical Scaling
- **APIM**: Upgrade from Developer to Standard/Premium for SLA and higher throughput
- **Capacity Units**: Application Gateway uses capacity units for scaling

### Performance Considerations
- **Latency**: +5–10ms per hop (Application Gateway, APIM)
- **Throughput**: Limited by SKU and capacity units
- **Connections**: Application Gateway supports up to 1 million connections
- **Requests/sec**: WAF_v2 can handle 10,000 RPS per capacity unit

## High Availability Design

### Redundancy
- **Application Gateway**: 2+ instances across availability zones
- **APIM Premium**: Multi-region deployment possible
- **Backend Services**: Deploy across availability zones
- **Key Vault**: Geo-redundant storage
- **Log Analytics**: Geo-redundant storage

### Failure Scenarios

**Application Gateway Instance Failure**:
- Auto-scaling triggers new instance
- Traffic shifted within 30–60 seconds
- Zero client impact if minimum 2 instances configured

**APIM Instance Failure**:
- Client connections drop if single instance
- Premium SKU: Other regions continue serving
- Standard/Developer: Requires manual failover

**Backend Service Failure**:
- Health probes detect failure
- Application Gateway removes unhealthy instance from pool
- Traffic redirected to healthy instances

**Key Vault Failure**:
- Certificates cached by Application Gateway
- APIM can operate briefly without Key Vault access
- Eventually impacts certificate renewal

## Security Architecture

### Defense in Depth

1. **Perimeter**: DDoS Standard protection (optional), WAF at Application Gateway
2. **Network**: NSGs restrict traffic between subnets
3. **Identity**: Managed identities for service-to-service auth
4. **Data**: SSL/TLS encryption in transit, Key Vault for secrets at rest
5. **Application**: APIM policies for API-level auth and authorization

### Threat Mitigation

**WAF Rules** (OWASP 3.2):
- SQL Injection: Detect and block SQL injection attempts
- XSS: Detect and block cross-site scripting payloads
- CSRF: Detect cross-site request forgery tokens
- Protocol Attacks: Detect malformed HTTP requests
- File Upload: Detect dangerous file uploads
- Bots: Optional bot protection rules

**Network Isolation**:
- Backend services not directly accessible from internet
- APIM requires Application Gateway as entry point
- NSGs enforce least-privilege access

**Access Control**:
- APIM Managed Identity for Key Vault access
- RBAC for Azure resource access
- API subscription keys for client authentication
- Optional: Azure AD integration for OAuth/JWT validation

## Disaster Recovery

### Backup Strategy

**Application Configuration**:
- Terraform state in remote backend
- Infrastructure as Code version controlled
- APIM policies exported and versioned

**Data**:
- Key Vault: Built-in backup via soft delete
- Certificates: Stored in Key Vault with versioning
- Logs: Long-term retention in Log Analytics

### Recovery Procedures

**Full Disaster Recovery**:
1. Re-deploy infrastructure using Terraform
2. Restore Key Vault certificates
3. Reconfigure APIM policies
4. Point DNS to new Application Gateway IP
5. Verify health checks pass

**RTO** (Recovery Time Objective): 15–30 minutes
**RPO** (Recovery Point Objective): 0 (no data loss)

## Cost Optimization

### Resource Rightsizing
- Monitor capacity unit utilization
- Scale down during off-peak hours
- Use Standard_v2 if WAF not required
- Consolidate APIs to reduce APIM instances

### Reserved Capacity
- Purchase 1-year or 3-year reservations
- Can save 30–50% on compute costs
- Suitable for stable production workloads

### Monitoring and Alerts
- Create alerts for high capacity utilization
- Trigger auto-scaling based on metrics
- Monitor WAF block rate and adjust rules
- Review log ingestion costs

## Operational Runbooks

### Adding a New Backend Service
1. Deploy service to backend subnet
2. Configure health probe for the service
3. Add backend address pool to Application Gateway
4. Create routing rule to the new pool
5. Test routing with sample requests

### Updating WAF Rules
1. Switch WAF to Detection mode for initial tuning
2. Review false positives in firewall logs
3. Add exclusions as needed
4. Switch back to Prevention mode
5. Monitor WAF block logs post-switch

### Certificate Rotation
1. Upload new PFX certificate to Key Vault
2. Update Application Gateway listener to reference new cert
3. Verify SSL/TLS connection succeeds
4. Archive the old certificate in Key Vault

## Deployment Dependencies

```
Resource Group
  ├── Virtual Network
  │   ├── App Gateway Subnet
  │   ├── APIM Subnet
  │   └── Backend Subnet
  ├── Network Security Groups
  ├── Public IP
  ├── Application Gateway (depends on PIP, VNet)
  ├── API Management (depends on VNet, Key Vault access)
  ├── Key Vault (depends on Resource Group)
  ├── Managed Identity (depends on Resource Group)
  ├── Log Analytics Workspace
  ├── Application Insights
  └── Diagnostic Settings (depends on all resources)
```

## Terraform Files

| File | Contents |
|------|----------|
| `terraform/main.tf` | Terraform and provider configuration |
| `terraform/locals.tf` | Local variables and naming conventions |
| `terraform/variables.tf` | Input variables with validations |
| `terraform/resource-group.tf` | Resource group |
| `terraform/networking.tf` | VNet, subnets, NSGs, Public IP, Private DNS Zone |
| `terraform/app-gateway.tf` | Application Gateway (WAF v2) |
| `terraform/api-management.tf` | APIM instance, product, logger, diagnostics |
| `terraform/key-vault.tf` | Key Vault, access policies, sample secret |
| `terraform/monitoring.tf` | Log Analytics, Application Insights, diagnostic settings |
| `terraform/rbac.tf` | Role assignments for managed identities |
| `terraform/outputs.tf` | Output values |

## References

- [Azure Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [API Gateway Pattern for Microservices](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)
- [Azure API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Web Application Firewall on Application Gateway](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
- [Azure Security Best Practices](https://learn.microsoft.com/en-us/azure/security/)
