# Batch Processing with Azure Batch - Bicep Deployment

This directory contains Bicep templates for deploying the Batch Processing architecture using Azure Batch.

## Prerequisites

- Azure CLI installed and configured
- Bicep CLI installed (`az bicep install`)
- An active Azure subscription
- Appropriate permissions to create resources in the target subscription

## Files

- `main.bicep` - Main Bicep template defining all resources
- `parameters.example.json` - Example parameter file (copy and customize)

## Quick Start

### 1. Prepare Parameters

Copy the example parameters file and customize it:

```bash
cp parameters.example.json parameters.json
```

Edit `parameters.json` with your specific values:
- Update `location` to your preferred Azure region
- Set `environment` (dev, staging, prod)
- Configure `projectName` for resource naming
- Adjust VM sizes and node counts based on workload
- Enable/disable optional features (VNet, Key Vault, Container Registry)

### 2. Validate Template

Validate the Bicep template before deployment:

```bash
az bicep build --file main.bicep
```

### 3. Deploy

#### Create Resource Group

```bash
az group create \
  --name rg-batch-dev \
  --location eastus
```

#### Deploy Template

```bash
az deployment group create \
  --resource-group rg-batch-dev \
  --template-file main.bicep \
  --parameters parameters.json
```

#### Deploy with Inline Parameters

```bash
az deployment group create \
  --resource-group rg-batch-dev \
  --template-file main.bicep \
  --parameters \
    environment=dev \
    projectName=batch \
    vmSize=Standard_D2s_v3 \
    dedicatedNodes=2 \
    enableAutoScale=false
```

## Configuration Options

### Basic Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `location` | Azure region | Resource group location | No |
| `environment` | Environment name | - | Yes |
| `projectName` | Project name for resources | - | Yes |
| `tags` | Resource tags | {} | No |

### Batch Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `batchAccountName` | Batch account name | Auto-generated | No |
| `poolName` | Batch pool name | batch-pool | No |
| `vmSize` | VM size for nodes | Standard_D2s_v3 | No |
| `dedicatedNodes` | Number of dedicated nodes | 2 | No |
| `lowPriorityNodes` | Number of low-priority nodes | 0 | No |
| `osType` | Operating system (Linux/Windows) | Linux | No |

Linux pools use Canonical Ubuntu 24.04 LTS with the Ubuntu 24.04 Batch agent. Windows pools use Windows Server 2022 Datacenter with the Windows amd64 agent. An existing pool may require a new pool name to change its VM configuration. Check supported images in the Batch account before moving jobs. [Microsoft’s Batch pool example](https://learn.microsoft.com/en-us/azure/batch/create-pool-extensions)

### Auto-Scaling Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableAutoScale` | Enable auto-scaling | false | No |
| `autoScaleFormula` | Auto-scale formula | Default formula | No |
| `autoScaleEvaluationInterval` | Evaluation interval (minutes) | 15 | No |

### Storage Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `storageAccountName` | Storage account name | Auto-generated | No |
| `storageAccountSku` | Storage SKU | Standard_LRS | No |

### Network Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableVnet` | Enable VNet integration | true | No |
| `vnetAddressPrefix` | VNet address space | 10.0.0.0/16 | No |
| `batchSubnetPrefix` | Batch subnet prefix | 10.0.1.0/24 | No |

### Security Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableKeyVault` | Enable Key Vault | true | No |
| `keyVaultSku` | Key Vault SKU | standard | No |

### Container Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableContainerRegistry` | Enable ACR | false | No |
| `containerRegistrySku` | ACR SKU | Standard | No |

### Monitoring Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableMonitoring` | Enable monitoring | true | No |
| `logRetentionDays` | Log retention days | 30 | No |
| `enableAppInsights` | Enable App Insights | true | No |

### Start Task Configuration

| Parameter | Description | Default | Required |
|-----------|-------------|---------|----------|
| `enableStartTask` | Enable start task | false | No |
| `startTaskCommand` | Start task command | Default echo command | No |

## Deployment Scenarios

### Development Environment

Minimal configuration for development and testing:

```bash
az deployment group create \
  --resource-group rg-batch-dev \
  --template-file main.bicep \
  --parameters \
    environment=dev \
    projectName=batch \
    vmSize=Standard_D2s_v3 \
    dedicatedNodes=1 \
    enableVnet=false \
    enableKeyVault=false \
    enableContainerRegistry=false
```

### Production Environment with Auto-Scaling

Full configuration with auto-scaling and all features:

```bash
az deployment group create \
  --resource-group rg-batch-prod \
  --template-file main.bicep \
  --parameters \
    environment=prod \
    projectName=batch \
    vmSize=Standard_D4s_v3 \
    enableAutoScale=true \
    autoScaleEvaluationInterval=10 \
    enableVnet=true \
    enableKeyVault=true \
    enableContainerRegistry=true \
    enableMonitoring=true \
    storageAccountSku=Standard_GRS
```

### Container-Based Workloads

Configuration for containerized batch jobs:

```bash
az deployment group create \
  --resource-group rg-batch-containers \
  --template-file main.bicep \
  --parameters \
    environment=prod \
    projectName=batch \
    vmSize=Standard_D4s_v3 \
    dedicatedNodes=3 \
    enableContainerRegistry=true \
    containerRegistrySku=Premium \
    enableVnet=true
```

## Outputs

The deployment provides the following outputs:

- `batchAccountId` - Batch account resource ID
- `batchAccountName` - Batch account name
- `batchAccountEndpoint` - Batch account endpoint URL
- `batchPoolId` - Batch pool resource ID
- `batchPoolName` - Batch pool name
- `storageAccountId` - Storage account resource ID
- `storageAccountName` - Storage account name
- `storageAccountPrimaryEndpoints` - Storage endpoints
- `keyVaultId` - Key Vault resource ID (if enabled)
- `keyVaultName` - Key Vault name (if enabled)
- `containerRegistryId` - Container Registry ID (if enabled)
- `containerRegistryName` - Container Registry name (if enabled)
- `containerRegistryLoginServer` - ACR login server (if enabled)
- `logAnalyticsWorkspaceId` - Log Analytics workspace ID (if enabled)
- `appInsightsId` - Application Insights ID (if enabled)
- `appInsightsInstrumentationKey` - App Insights key (if enabled)
- `vnetId` - Virtual Network ID (if enabled)
- `batchSubnetId` - Batch subnet ID (if enabled)

### Retrieve Outputs

```bash
az deployment group show \
  --resource-group rg-batch-dev \
  --name main \
  --query properties.outputs
```

## Post-Deployment Steps

### 1. Verify Batch Account

```bash
# Get batch account details
az batch account show \
  --name <batch-account-name> \
  --resource-group rg-batch-dev

# List pools
az batch pool list \
  --account-name <batch-account-name> \
  --resource-group rg-batch-dev
```

### 2. Configure Batch Account Keys

```bash
# Get batch account keys
az batch account keys list \
  --name <batch-account-name> \
  --resource-group rg-batch-dev
```

### 3. Upload Application Packages (Optional)

```bash
# Create application package
az batch application create \
  --resource-group rg-batch-dev \
  --name <batch-account-name> \
  --application-name myapp

# Upload package version
az batch application package create \
  --resource-group rg-batch-dev \
  --name <batch-account-name> \
  --application-name myapp \
  --version 1.0 \
  --package-file ./myapp.zip
```

### 4. Test Batch Job Submission

See the `../examples/` directory for sample batch job scripts.

## Monitoring

### View Batch Metrics

```bash
# View pool metrics
az monitor metrics list \
  --resource <batch-account-id> \
  --metric "TaskStartEvent" "TaskCompleteEvent" \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-02T00:00:00Z
```

### Query Logs

```bash
# Query batch logs in Log Analytics
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "AzureDiagnostics | where ResourceType == 'BATCHACCOUNTS' | take 100"
```

## Cleanup

### Delete Deployment

```bash
az deployment group delete \
  --resource-group rg-batch-dev \
  --name main
```

### Delete Resource Group

```bash
az group delete \
  --name rg-batch-dev \
  --yes \
  --no-wait
```

## Troubleshooting

### Common Issues

1. **Pool Creation Fails**
   - Verify VM size is available in the region
   - Check quota limits for the subscription
   - Ensure subnet has sufficient IP addresses

2. **VNet Integration Issues**
   - Verify NSG rules allow Batch node management traffic
   - Check service endpoints are enabled on the subnet
   - Ensure subnet is not used by other services

3. **Storage Access Issues**
   - Verify storage account firewall rules
   - Check managed identity has appropriate RBAC roles
   - Ensure storage account key is stored in Key Vault

4. **Container Registry Access**
   - Verify ACR admin user is enabled
   - Check network connectivity from batch nodes
   - Ensure credentials are properly configured

### Validation Commands

```bash
# Validate Bicep syntax
az bicep build --file main.bicep

# What-if deployment (preview changes)
az deployment group what-if \
  --resource-group rg-batch-dev \
  --template-file main.bicep \
  --parameters parameters.json

# Validate deployment
az deployment group validate \
  --resource-group rg-batch-dev \
  --template-file main.bicep \
  --parameters parameters.json
```

## Additional Resources

- [Azure Batch Documentation](https://learn.microsoft.com/en-us/azure/batch/)
- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Batch Best Practices](https://learn.microsoft.com/en-us/azure/batch/best-practices)
- [Batch Pool Auto-scaling](https://learn.microsoft.com/en-us/azure/batch/batch-automatic-scaling)

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Review Azure Batch documentation
3. Check Azure service health status
4. Contact Azure support if needed
