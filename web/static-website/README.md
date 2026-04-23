# Static Website with Azure Static Web Apps

## Summary

This architecture demonstrates a modern static website deployment using Azure Static Web Apps with integrated CDN, custom domains, and serverless API support. It's ideal for JAMstack applications, SPAs, and static content sites.

## Source

- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/static-web-app-with-api
- Source Status: Implemented

## Classification

- Category: web
- Implementation Status: planned
- Solution Slug: `static-website`

## Architecture Overview

This solution demonstrates a static website architecture using:
- **Azure Static Web Apps**: Hosting for static content and SPAs
- **Azure Functions**: Serverless API backend (integrated)
- **Azure CDN**: Global content delivery (built-in)
- **GitHub/Azure DevOps**: CI/CD integration
- **Azure Front Door**: Optional advanced routing and WAF

## Key Features

- **Global Distribution**: Built-in CDN for fast content delivery
- **Automatic Deployment**: CI/CD from GitHub or Azure DevOps
- **Serverless APIs**: Integrated Azure Functions support
- **Custom Domains**: Free SSL certificates
- **Authentication**: Built-in authentication providers
- **Preview Environments**: Automatic staging environments for PRs

## Deployed Azure Resources

- Azure Static Web Apps instance
- Azure Functions (integrated, optional)
- Storage Account (managed by Static Web Apps)
- CDN endpoints (built-in)
- Custom domain and SSL certificate (optional)

## Prerequisites

- Azure subscription
- GitHub or Azure DevOps account
- Static site generator or SPA framework (React, Vue, Angular, etc.)
- Node.js for local development

## Architecture Components

### Azure Static Web Apps
- Hosts static HTML, CSS, JavaScript, and assets
- Integrated CDN for global distribution
- Automatic HTTPS with custom domains
- Built-in authentication (Azure AD, GitHub, Twitter, etc.)
- Staging environments for pull requests
- API integration with Azure Functions

### Integrated Azure Functions
- Serverless API endpoints
- Automatic routing under /api path
- Shared authentication context
- No separate deployment required

### CI/CD Integration
- Automatic builds on git push
- GitHub Actions or Azure Pipelines
- Preview deployments for pull requests
- Production deployment on merge

## Configuration Options

Key configuration parameters:
- Static Web Apps SKU (Free or Standard)
- Build configuration (framework, output directory)
- API location and runtime
- Custom domain settings
- Authentication providers
- Routing rules and redirects
- Environment variables

## Security Considerations

- HTTPS enforced by default
- Built-in DDoS protection
- Authentication and authorization built-in
- Role-based access control for APIs
- Environment variable encryption
- Content Security Policy headers
- CORS configuration

## Cost Considerations

- Free tier: 100 GB bandwidth, 0.5 GB storage per app
- Standard tier: 100 GB bandwidth included, additional bandwidth charged
- Azure Functions: Included in Standard tier, separate billing in Free tier
- Custom domains: Free SSL certificates included

Cost optimization tips:
- Use Free tier for personal projects and small sites
- Standard tier for production workloads
- Monitor bandwidth usage
- Optimize images and assets
- Use CDN caching effectively

## Operational Considerations

- Configure custom domains and SSL
- Set up authentication providers
- Configure routing rules in staticwebapp.config.json
- Implement monitoring with Application Insights
- Set up alerts for availability and performance
- Use preview environments for testing
- Implement proper caching strategies

## Known Gaps

- Infrastructure as code (Terraform/Bicep) not yet implemented
- Sample static site code not included
- Authentication configuration examples not provided
- Advanced routing scenarios not documented
- Performance optimization guide not included

## Next Steps

1. Create Terraform or Bicep templates
2. Add sample static site (React/Vue/Angular)
3. Document authentication setup
4. Add staticwebapp.config.json examples
5. Create API function examples
6. Document custom domain configuration
7. Add performance optimization guide
8. Create monitoring dashboard templates