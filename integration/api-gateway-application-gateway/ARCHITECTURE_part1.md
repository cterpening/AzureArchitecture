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
│          │ • Rate Limiting                        │                     │
│          └────────────────────────────────────────┘                     │
│                              │                                           │
│                              ↓                                           │
│          ┌────────────────────────────────────────┐                     │
│          │  Azure Virtual Network (10.0.0.0/16)   │                     │
│          │                                        │                     │
│          │  ┌──────────────────────────────────┐  │                     │
│          │  │  App Gateway Subnet (10.0.1/24)  │  │                     │
│          │  │  • NSG: Inbound 80,443,65200-   │  │                     │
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
│          │  │  │ • Developer/Standard/Premium │  │  │                     │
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
- **Instances**: 2-32 (auto-scalable)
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
   - NSG allows: HTTP (80), HTTPS (443), Gateway Manager (65200-65535)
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

**Key V