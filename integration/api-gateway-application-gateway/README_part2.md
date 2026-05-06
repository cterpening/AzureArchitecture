lated Patterns
- **Azure Front Door**: Global HTTP load balancer with CDN
- **API Management**: Full API lifecycle management
- **Secure Hybrid Network**: On-premises connectivity
- **Microservices on AKS**: Container-based backends
- **Event-Driven Architecture**: Async backend processing

## CAF Compliance

### Naming Conventions
Resources follow CAF naming conventions:
- Application Gateway: `agw-<workload>-<env>-<region>`
- Public IP: `pip-agw-<workload>-<env>-<region>`
- Virtual Network: `vnet-<workload>-<env>-<region>`
- Key Vault: `kv-<workload>-<env>-<suffix>`
- Log Analytics: `log-<workload>-<env>-<region>`

### Tagging Strategy
All resources include mandatory CAF tags:
- Environment, Workload, Owner, ManagedBy, CostCenter, DataClassification

### Security Baseline
- Managed identities for Key Vault access
- WAF enabled with OWASP rules
- Diagnostic logging to Log Analytics
- NSGs on all subnets
- TLS 1.2 minimum

## Additional Resources
- [Application Gateway documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [WAF on Application Gateway](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
- [API Gateway pattern](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)
- [API Management documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Application Gateway best practices](https://learn.microsoft.com/en-us/azure/application-gateway/configuration-overview)
