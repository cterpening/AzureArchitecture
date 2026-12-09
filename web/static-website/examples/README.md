# Static Website - Example Code

This directory contains a simple static website example for Azure Static Web Apps.

## Overview

This example demonstrates:
- Responsive HTML/CSS/JavaScript website
- API integration with Azure Functions
- Static Web Apps configuration
- Modern web development practices

## Project Structure

```
examples/
├── index.html                    # Main HTML page
├── styles.css                    # Stylesheet
├── app.js                        # JavaScript functionality
├── staticwebapp.config.json      # Static Web Apps configuration
└── README.md                     # This file
```

## Local Development

1. **Serve locally:**
   ```bash
   # Using Python
   python -m http.server 8000
   
   # Using Node.js
   npx http-server
   
   # Using VS Code Live Server extension
   # Right-click index.html -> Open with Live Server
   ```

2. **View in browser:**
   ```
   http://localhost:8000
   ```

## Deploying to Azure Static Web Apps

### Option 1: Using Azure CLI

```bash
# Deploy the static site
az staticwebapp deploy \
  --name <static-web-app-name> \
  --resource-group <resource-group> \
  --source .
```

### Option 2: Using GitHub Actions

1. **Connect your repository:**
   - Go to Azure Portal
   - Navigate to your Static Web App
   - Click "Manage deployment token"
   - Copy the token

2. **Add GitHub secret:**
   - Go to your GitHub repository
   - Settings → Secrets → New repository secret
   - Name: `AZURE_STATIC_WEB_APPS_API_TOKEN`
   - Value: Paste the deployment token

3. **Create workflow file** (`.github/workflows/azure-static-web-apps.yml`):
   ```yaml
   name: Azure Static Web Apps CI/CD

   on:
     push:
       branches:
         - main
     pull_request:
       types: [opened, synchronize, reopened, closed]
       branches:
         - main

   jobs:
     build_and_deploy_job:
       runs-on: ubuntu-latest
       name: Build and Deploy Job
       steps:
         - uses: actions/checkout@v3
           with:
             submodules: true
         - name: Build And Deploy
           uses: Azure/static-web-apps-deploy@v1
           with:
             azure_static_web_apps_api_token: ${{ secrets.AZURE_STATIC_WEB_APPS_API_TOKEN }}
             repo_token: ${{ secrets.GITHUB_TOKEN }}
             action: "upload"
             app_location: "/examples"
             api_location: ""
             output_location: ""
   ```

### Option 3: Manual Upload

```bash
# Create a zip file
zip -r site.zip index.html styles.css app.js staticwebapp.config.json

# Upload via Azure Portal
# Navigate to Static Web App → Deployment → Upload
```

## Configuration

### staticwebapp.config.json

This file configures:
- **Routes**: URL routing and access control
- **Navigation Fallback**: SPA routing support
- **Response Overrides**: Custom error pages
- **Global Headers**: Security headers
- **MIME Types**: Content type mappings

### Key Configuration Options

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

## Adding an API

1. **Create API folder:**
   ```bash
   mkdir api
   cd api
   ```

2. **Create function:**
   ```javascript
   // api/message/index.js
   module.exports = async function (context, req) {
       context.res = {
           body: {
               message: "Hello from Azure Static Web Apps!",
               timestamp: new Date().toISOString()
           }
       };
   };
   ```

3. **Update staticwebapp.config.json:**
   ```json
   {
     "platform": {
       "apiRuntime": "node:22"
     }
   }
   ```

## Authentication

### Enable Authentication

Add to `staticwebapp.config.json`:
```json
{
  "auth": {
    "identityProviders": {
      "azureActiveDirectory": {
        "registration": {
          "openIdIssuer": "https://login.microsoftonline.com/<tenant-id>",
          "clientIdSettingName": "AAD_CLIENT_ID",
          "clientSecretSettingName": "AAD_CLIENT_SECRET"
        }
      }
    }
  }
}
```

### Access User Information

```javascript
// Get user info
fetch('/.auth/me')
  .then(response => response.json())
  .then(data => console.log(data));

// Login
window.location.href = '/.auth/login/aad';

// Logout
window.location.href = '/.auth/logout';
```

## Custom Domains

1. **Add custom domain in Azure Portal:**
   - Navigate to Static Web App
   - Custom domains → Add
   - Enter your domain name

2. **Configure DNS:**
   - Add CNAME record pointing to your Static Web App URL
   - Or add TXT record for validation

3. **SSL Certificate:**
   - Automatically provisioned by Azure
   - Free and auto-renewed

## Performance Optimization

### Image Optimization
```html
<!-- Use modern formats -->
<picture>
  <source srcset="image.webp" type="image/webp">
  <img src="image.jpg" alt="Description">
</picture>
```

### Lazy Loading
```html
<img src="image.jpg" loading="lazy" alt="Description">
```

### Caching
```json
{
  "routes": [
    {
      "route": "/images/*",
      "headers": {
        "cache-control": "public, max-age=31536000, immutable"
      }
    }
  ]
}
```

## Monitoring

### Application Insights Integration

Add to your HTML:
```html
<script>
  var appInsights = window.appInsights || function(config) {
    // Application Insights initialization
  }({
    instrumentationKey: "YOUR_INSTRUMENTATION_KEY"
  });
</script>
```

## Troubleshooting

### Site not loading
- Check build output location in workflow
- Verify staticwebapp.config.json syntax
- Check browser console for errors

### API not working
- Ensure API folder is in correct location
- Check function.json configuration
- Verify CORS settings

### Authentication issues
- Verify identity provider configuration
- Check redirect URIs
- Ensure proper role assignments

## Best Practices

1. **Use staticwebapp.config.json** for all configuration
2. **Implement proper error pages** (404, 401, etc.)
3. **Add security headers** in global headers
4. **Optimize assets** (minify, compress, lazy load)
5. **Use CDN-friendly** caching strategies
6. **Test locally** before deploying
7. **Use preview environments** for testing changes

## Additional Resources

- [Static Web Apps Documentation](https://docs.microsoft.com/azure/static-web-apps/)
- [Configuration Reference](https://docs.microsoft.com/azure/static-web-apps/configuration)
- [API Integration](https://docs.microsoft.com/azure/static-web-apps/apis)
- [Authentication](https://docs.microsoft.com/azure/static-web-apps/authentication-authorization)