ault**:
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
- **Retention**: 30 days (configurable 30-730)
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
  ├─ /api/users → APIM → User Service
  ├─ /api/orders → APIM → Order Service
  └─ /health → Direct backend → Health Check Service
```

## Scalability Characteristics

### Horizontal Scaling
- **Application Gateway**: Auto-scales 2-32 instances based on traffic
- **APIM**: Premium SKU supports auto-scaling; Standard and Developer require manual scaling
- **Backend Services**: Scale independently based on load

### Vertical Scaling
- **Application Gateway**: Upgrade from WAF_v2 to higher tiers (not available)
- **APIM**: Upgrade from Developer to Standard/Premium
- **Capacity Units**: Application Gateway uses capacity units for scaling

### Performance Considerations
- **Latency**: +5-10ms per hop (Application Gateway, APIM)
- **Throughput**: Limited by SKU and capacity units
- **Connections**: Application Gateway supports 1 million connections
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
- Traffic shifted within 30-60 seconds
- Zero client impact if minimum 2 instances

**APIM Instance Failure**:
- Client connections drop if single instance
- Premium SKU: Other regions continue serving
- Standard/Developer: Requires manual failover

**Backend Service Failure**:
- Health probes detect failure
- Application Gateway removes from pool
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
- Optional: Azure AD integration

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

**RTO** (Recovery Time Objective): 15-30 minutes
**RPO** (Recovery Point Objective): 0 (no data loss)

## Cost Optimization

### Resource Rightsizing
- Monitor capacity unit utilization
- Scale down during off-peak hours
- Use Standard_v2 if WAF not required
- Consolidate APIs to reduce APIM instances

### Reserved Capacity
- Purchase 1-year or 3-year reservations
- Can save 30-50% on compute costs
- Suitable for stable production workloads

### Monitoring and Alerts
- Create alerts for high capacity utilization
- Trigger auto-scaling based on metrics
- Monitor WAF block rate and adjust rules
- Review log ingestion costs

## Operational Runbooks

### Adding New Backend Service
1. Deploy service to backend subnet
2. Configure health probe for service
3. Add backend address pool to Application Gateway
4. Create routing rule to new pool
5. Test routing with sample requests

### Updating WAF Rules
1. Test rule changes in Detection mode
2. Review false positives in logs
3. Switch to Prevention mode
4. Monitor WAF logs for blocks
5. Adjust as needed

### Certificate Rotation
1. Upload new certificate to Key Vault
2. Update Application Gateway listener to new cert
3. Verify SSL/TLS connection succeeds
4. Mark old certificate as archived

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

## Terraform Modules and Files

- `main.tf` - Terraform configuration and providers
- `locals.tf` - Local variables and naming conventions
- `variables.tf` - Input variables with validations
- `resource-group.tf` - Resource group creation
- `networking.tf` - VNet, subnets, NSGs, Public IP, DNS
- `app-gateway.tf` - Application Gateway configuration
- `api-management.tf` - APIM instance and policies
- `key-vault.tf` - Key Vault and access policies
- `monitoring.tf` - Log Analytics, Application Insights, Diagnostics
- `rbac.tf` - Role assignments for managed identities
- `outputs.tf` - Output values for reference

## References and Resources

- [Azure Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [API Gateway Pattern](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)
- [API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Web Application Firewall Rules](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
- [Azure Security Best Practices](https://learn.microsoft.com/en-us/azure/security/)
