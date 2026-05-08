# API Gateway with Application Gateway - Bicep Implementation

This directory contains Bicep templates for deploying an API Gateway with Azure Application Gateway and API Management.

## Files

- `main.bicep` - Main Bicep template
- `parameters.example.json` - Example parameters file

## Prerequisites

- Azure CLI with Bicep support
- An existing resource group
- Appropriate permissions to create resources

## Deployment

### Validate the template

```bash
az bicep build --file main.bicep
```

### Deploy using Azure CLI

```bash
# Copy and edit the parameters file
cp parameters.example.json parameters.json

# Deploy the template
az deployment group create \
  --resource-group <resource-group-name> \
  --template-file main.bicep \
  --parameters parameters.json
```

### Deploy using Azure Portal

1. Navigate to your resource group
2. Click "Add" or "Create resources"
3. Search for "Template deployment"
4. Click "Create"
5. Click "Build your own template in the editor"
6. Paste the contents of `main.bicep`
7. Click "Save"
8. Fill in the parameters
9. Click "Review + Create"
10. Click "Create"

## Parameters

| Parameter | Description | Type | Default |
|-----------|-------------|------|----------|
| `location` | Azure region | string | resourceGroup().location |
| `environment` | Environment name (dev, staging, prod) | string | dev |
| `projectName` | Project name for resource naming | string | api-gateway |
| `appGatewaySku` | Application Gateway SKU | string | WAF_v2 |
| `appGatewayCapacity` | Number of instances | int | 2 |
| `apimSku` | API Management SKU (Developer, Standard, Premium) | string | Developer |
| `apimPublisherName` | APIM publisher name | string | API Publisher |
| `apimPublisherEmail` | APIM publisher email | string | admin@contoso.com |
| `vnetAddressSpace` | VNet address space | string | 10.0.0.0/16 |
| `appGatewaySubnetCidr` | App Gateway subnet | string | 10.0.1.0/24 |
| `apimSubnetCidr` | APIM subnet | string | 10.0.2.0/24 |
| `backendSubnetCidr` | Backend subnet | string | 10.0.3.0/24 |
| `wafMode` | WAF mode (Detection, Prevention) | string | Prevention |
| `logRetentionDays` | Log retention period | int | 30 |
| `tags` | Additional tags | object | {} |

## Outputs

- `resourceGroupName` - Name of the resource group
- `appGatewayId` - Application Gateway resource ID
- `appGatewayPublicIp` - Application Gateway public IP address
- `apimId` - API Management resource ID
- `vnetId` - Virtual Network resource ID
- `keyVaultId` - Key Vault resource ID
- `logAnalyticsWorkspaceId` - Log Analytics Workspace resource ID

## Post-Deployment Configuration

After deployment, you need to:

1. **Configure backend pools**: Add backend API URLs to the Application Gateway backend address pool
2. **Configure APIM policies**: Add routing policies and rate limiting as needed
3. **Configure DNS**: Point your domain to the Application Gateway public IP
4. **Configure certificates**: Upload SSL certificates to the Application Gateway and Key Vault
5. **Configure APIs**: Import OpenAPI specifications into APIM

## Security Considerations

- WAF is enabled with OWASP 3.2 rules in Prevention mode
- APIM is deployed in Internal VNet mode for private access
- All secrets are stored in Key Vault
- Network Security Groups restrict traffic between components
- Soft delete protection is enabled on Key Vault
