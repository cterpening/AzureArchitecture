ol changes apply immediately
- WAF rule changes apply within minutes

### Monitoring and Alerting
- Alert on: high latency (>2s), error rate (>5%), WAF blocks
- Monitor capacity unit utilization
- Track backend health probe failures
- Review WAF logs for false positives
- Monitor APIM API call success/failure rates

### Scaling
- Auto-scaling responds to traffic within 2-3 minutes
- Set minimum instances >= 2 for production
- Monitor capacity unit consumption
- Plan for cold-start latency with auto-scaling
- APIM scaling varies by SKU (instant for Premium, manual for others)

### Troubleshooting
- Use Application Gateway Access logs for request tracing
- Check backend health probes in Azure Portal
- Review WAF logs for blocked legitimate traffic
- Use Connection Draining for zero-downtime backend updates
- Verify NSG rules allow required traffic
- Check APIM diagnostic settings for API call tracing

## Known Gaps and Limitations

### Current Limitations
- No mutual TLS (mTLS) configuration between App Gateway and APIM
- No advanced WAF custom rule examples
- No multi-region active-active configuration
- No Private Link integration for backends
- No Azure Front Door integration example

### Not Included
- Application-specific backend configurations
- Certificate automation (Let's Encrypt via Key Vault)
- Custom WAF rule sets for specific applications
- Advanced APIM policies (transformation, mediation)
- CI/CD pipeline integration
- APIM developer portal customization

## Next Steps and Enhancements

1. **Add Azure Front Door**: For global load balancing and DDoS protection
2. **Implement Private Link**: For secure backend connectivity
3. **Configure mTLS**: Between Application Gateway and backend services
4. **Add certificate automation**: Using Azure Automation or Key Vault
5. **Create custom WAF rules**: For application-specific threats
6. **Implement APIM policies**: For request/response transformation
7. **Setup multi-region**: For geo-redundancy
8. **Add observability**: Distributed tracing with Application Insights

## Related References

- [API Gateway Pattern](https://learn.microsoft.com/en-us/azure/architecture/microservices/design/gateway)
- [Application Gateway Documentation](https://learn.microsoft.com/en-us/azure/application-gateway/)
- [API Management Documentation](https://learn.microsoft.com/en-us/azure/api-management/)
- [Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/architecture/framework/)
- [Security Best Practices](https://learn.microsoft.com/en-us/azure/security/fundamentals/)
