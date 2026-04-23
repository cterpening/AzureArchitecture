# Static Website - Architecture Documentation

## Overview

This architecture implements a modern static website pattern using Azure Static Web Apps. It provides global CDN distribution, automatic HTTPS, integrated serverless APIs, and built-in CI/CD capabilities.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         Azure Cloud                              │
│                                                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │              Azure Static Web Apps                          │ │
│  │                                                              │ │
│  │  ┌──────────────┐         ┌─────────────────┐             │ │
│  │  │              │         │                 │             │ │
│  │  │  Static      │         │  Serverless     │             │ │
│  │  │  Content     │         │  API            │             │ │
│  │  │  (HTML/CSS/  │         │  (Functions)    │             │ │
│  │  │   JS)        │         │                 │             │ │
│  │  │              │         │                 │             │ │
│  │  └──────────────┘         └─────────────────┘             │ │
│  │                                                              │ │
│  │  ┌──────────────────────────────────────────┐             │ │
│  │  │         Built-in CDN                      │             │ │
│  │  │  (Global Content Delivery)                │             │ │
│  │  └──────────────────────────────────────────┘             │ │
│  │                                                              │ │
│  │  ┌──────────────────────────────────────────┐             │ │
│  │  │    Authentication Providers               │             │ │
│  │  │  (Azure AD, GitHub, Twitter, etc.)        │             │ │
│  │  └──────────────────────────────────────────┘             │ │
│  └────────────────────────────────────────────────────────────┘ │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘

Users ──HTTPS──▶ CDN ──▶ Static Content + Serverless APIs
```

## Components

### 1. Azure Static Web Apps

**Purpose**: Unified platform for hosting static websites with integrated features.

**Key Features**:
- Global CDN distribution
- Automatic HTTPS with free SSL certificates
- Custom domain support
- Integrated Azure Functions for APIs
- Built-in authentication
- Automatic preview environments for PRs
- GitHub/Azure DevOps integration

**Configuration**:
- SKU: Free or Standard
- Location: Limited regions (eastus2, westus2, etc.)
- Build configuration in staticwebapp.config.json

### 2. Static Content Hosting

**Supported Frameworks**:
- React, Vue, Angular, Svelte
- Next.js, Gatsby, Hugo, Jekyll
- Plain HTML/CSS/JavaScript
- Blazor WebAssembly

**Features**:
- Automatic builds on git push
- Build caching
- Asset optimization
- Gzip compression

### 3. Integrated Azure Functions

**Purpose**: Serverless API backend integrated with static site.

**Features**:
- Automatic routing under /api path
- Shared authentication context
- No separate deployment needed
- Supports multiple languages

### 4. Built-in CDN

**Features**:
- Global edge locations
- Automatic caching
- DDoS protection
- Custom cache rules

### 5. Authentication

**Supported Providers**:
- Azure Active Directory
- GitHub
- Twitter
- Google
- Facebook
- Custom OpenID Connect

**Features**:
- Pre-configured authentication
- Role-based access control
- User information API
- Logout functionality

## Data Flow

### Static Content Request

1. **User Request**:
   - User navigates to website URL
   - Request hits nearest CDN edge location
   - CDN checks cache

2. **Content Delivery**:
   - If cached: Serve from edge
   - If not cached: Fetch from origin, cache, serve
   - HTTPS enforced automatically

3. **API Request**:
   - Request to /api/* routes to Azure Functions
   - Function executes and returns response
   - Response can be cached based on headers

### CI/CD Flow

1. **Code Push**:
   - Developer pushes to GitHub/Azure DevOps
   - Webhook triggers Static Web Apps build

2. **Build Process**:
   - Static Web Apps runs build command
   - Generates static assets
   - Deploys to global CDN

3. **Preview Environments**:
   - Pull requests get automatic preview URLs
   - Test changes before merging
   - Preview environments deleted on PR close

## Security Architecture

### HTTPS and SSL
- Automatic HTTPS enforcement
- Free SSL certificates
- Custom domain SSL support
- TLS 1.2+ required

### Authentication
- Built-in authentication providers
- No code required for basic auth
- Custom authentication possible
- JWT token-based

### Authorization
- Role-based access control
- Route-level restrictions
- API-level restrictions
- Custom authorization logic

### Content Security
- Content Security Policy headers
- CORS configuration
- Request validation
- DDoS protection

## Scalability

### Global Distribution
- Automatic CDN distribution
- Edge caching
- Geographic load balancing
- No manual scaling needed

### Performance
- Static content: Near-instant load times
- API calls: Serverless auto-scaling
- Build times: Parallel builds
- Cache invalidation: Automatic

## Cost Optimization

### Free Tier
- 100 GB bandwidth/month
- 0.5 GB storage
- Custom domains with SSL
- Unlimited preview environments
- Perfect for personal projects

### Standard Tier
- $9/month base
- 100 GB bandwidth included
- Additional bandwidth: $0.20/GB
- Increased build minutes
- SLA support

### Cost Reduction Tips
- Use Free tier for development
- Optimize images and assets
- Implement proper caching
- Monitor bandwidth usage

## Monitoring and Operations

### Built-in Monitoring
- Request metrics
- Error rates
- Bandwidth usage
- Build history

### Application Insights (Optional)
- Custom telemetry
- Performance monitoring
- User analytics
- Error tracking

### Deployment
- GitHub Actions (automatic)
- Azure DevOps Pipelines
- Azure CLI
- Manual upload

## Configuration

### staticwebapp.config.json

```json
{
  "routes": [
    {
      "route": "/admin/*",
      "allowedRoles": ["admin"]
    }
  ],
  "navigationFallback": {
    "rewrite": "/index.html"
  },
  "responseOverrides": {
    "404": {
      "rewrite": "/404.html"
    }
  }
}
```

## Best Practices

1. **Use staticwebapp.config.json** for routing and redirects
2. **Implement proper caching** headers
3. **Optimize assets** (images, CSS, JS)
4. **Use preview environments** for testing
5. **Enable authentication** for protected content
6. **Monitor bandwidth** usage
7. **Implement proper error pages**
8. **Use environment variables** for configuration

## Limitations

- Limited to static content (no server-side rendering)
- API timeout: 10 minutes
- Build timeout: 45 minutes (Free), 60 minutes (Standard)
- Storage limits per tier
- Limited regions for Static Web Apps

## Future Enhancements

- Server-side rendering support
- Edge computing capabilities
- Advanced caching strategies
- Multi-region deployments
- A/B testing features

## References

- [Azure Static Web Apps Documentation](https://docs.microsoft.com/azure/static-web-apps/)
- [Configuration Reference](https://docs.microsoft.com/azure/static-web-apps/configuration)
- [Authentication and Authorization](https://docs.microsoft.com/azure/static-web-apps/authentication-authorization)