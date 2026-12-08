# AKS Baseline - Bicep Deployment

This directory contains the Bicep implementation for deploying the AKS baseline architecture.

## Prerequisites

- Azure CLI (version 2.50.0 or later) with Bicep support
- Azure subscription with appropriate permissions
- Sufficient Azure quota for AKS resources
- Understanding of Kubernetes concepts

## Files

- `main.bicep` - Main Bicep template defining all Azure resources
- `parameters.example.json` - Example parameter values (copy and customize)

## Deployment Steps

### 1. Login to Azure

```bash
az login
```

### 2. Set Subscription

```bash
az account set --subscription <subscription-id>
```

### 3. Create Resource Group

```bash
az group create \
  --name rg-aks-baseline-prod \
  --location eastus
```

### 4. Prepare Parameters

Copy the example parameters file and customize it:

```bash
cp parameters.example.json parameters.json
```

Edit `parameters.json` with your specific values:
- Update `acrName` to be globally unique (alphanumeric only)
- Add your Azure AD group IDs to `adminGroupObjectIds` if needed
- Adjust node counts, VM sizes, and other settings as required
- Update `authorizedIpRanges` with your IP addresses for API server access

**Important**: Do not commit `parameters.json` to version control if it contains sensitive information.

### 5. Validate Deployment

Validate the template before deploying:

```bash
az deployment group validate \
  --resource-group rg-aks-baseline-prod \
  --template-file main.bicep \
  --parameters parameters.json
```

### 6. Preview Changes (What-If)

See what resources will be created:

```bash
az deployment group what-if \
  --resource-group rg-aks-baseline-prod \
  --template-file main.bicep \
  --parameters parameters.json
```

### 7. Deploy

Deploy the AKS baseline architecture:

```bash
az deployment group create \
  --resource-group rg-aks-baseline-prod \
  --template-file main.bicep \
  --parameters parameters.json \
  --name aks-baseline-deployment
```

**Note**: Deployment typically takes 10-15 minutes.

### 8. Get Deployment Outputs

Retrieve deployment outputs:

```bash
az deployment group show \
  --resource-group rg-aks-baseline-prod \
  --name aks-baseline-deployment \
  --query properties.outputs
```

### 9. Get Cluster Credentials

Connect to your AKS cluster:

```bash
az aks get-credentials \
  --resource-group rg-aks-baseline-prod \
  --name aks-baseline-prod
```

### 10. Verify Cluster

Verify the cluster is running:

```bash
kubectl get nodes
kubectl get namespaces
kubectl get pods --all-namespaces
```

## Parameters

### Required Parameters

| Parameter | Description | Example |
|-----------|-------------|---------|
| `clusterName` | Name of the AKS cluster | `aks-baseline-prod` |
| `dnsPrefix` | DNS prefix for the cluster | `aks-baseline-prod` |
| `acrName` | Azure Container Registry name (globally unique) | `acraksbaselineprod` |

### Network Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `vnetAddressSpace` | Virtual network address space | `10.0.0.0/16` |
| `systemNodeSubnetPrefix` | System node subnet prefix | `10.0.0.0/22` |
| `userNodeSubnetPrefix` | User node subnet prefix | `10.0.4.0/22` |
| `podSubnetPrefix` | Pod subnet prefix | `10.0.8.0/20` |
| `serviceCidr` | Kubernetes service CIDR | `10.1.0.0/16` |
| `dnsServiceIp` | Kubernetes DNS service IP | `10.1.0.10` |
| `networkPlugin` | Network plugin (azure or kubenet) | `azure` |
| `networkPolicy` | Network policy (azure, calico, or empty) | `azure` |

### Node Pool Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `systemNodeCount` | System node pool size | `3` |
| `systemNodeVmSize` | System node VM size | `Standard_D4s_v3` |
| `systemNodeOsDiskSizeGb` | System node OS disk size | `128` |
| `userNodeCountMin` | User node pool minimum | `3` |
| `userNodeCountMax` | User node pool maximum | `10` |
| `userNodeVmSize` | User node VM size | `Standard_D4s_v3` |
| `userNodeOsDiskSizeGb` | User node OS disk size | `128` |
| `enableAutoScaling` | Enable autoscaling | `true` |

### Security Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `enablePrivateCluster` | Enable private cluster | `false` |
| `authorizedIpRanges` | Authorized IP ranges for API server | `[]` |
| `adminGroupObjectIds` | Azure AD admin group IDs | `[]` |
| `enableAzureRbac` | Enable Azure RBAC | `true` |

### Add-on Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `enableAzurePolicy` | Enable Azure Policy | `true` |
| `enableKeyVaultSecretsProvider` | Enable Key Vault secrets provider | `true` |
| `enableOmsAgent` | Enable Container Insights | `true` |

### Other Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `location` | Azure region | Resource group location |
| `kubernetesVersion` | Optional version offered in the target region | AKS regional default |
| `skuTier` | AKS SKU tier (Free or Standard) | `Standard` |
| `acrSku` | ACR SKU (Basic, Standard, Premium) | `Standard` |
| `logAnalyticsRetentionDays` | Log retention in days | `30` |

## Post-Deployment

### Configure kubectl Context

```bash
# Set current context
kubectl config use-context aks-baseline-prod

# View cluster info
kubectl cluster-info

# View nodes
kubectl get nodes -o wide
```

### Deploy Sample Application

```bash
# Navigate to examples directory
cd ../examples

# Apply Kubernetes manifests
kubectl apply -f namespace.yaml
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
```

### Access Container Registry

```bash
# Login to ACR
az acr login --name acraksbaselineprod

# List repositories
az acr repository list --name acraksbaselineprod
```

### View Logs and Metrics

```bash
# View Container Insights in Azure Portal
# Navigate to: AKS Cluster > Monitoring > Insights

# Query logs using Azure CLI
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "ContainerLog | limit 10"
```

## Updating the Deployment

To update the deployment with new parameters:

```bash
az deployment group create \
  --resource-group rg-aks-baseline-prod \
  --template-file main.bicep \
  --parameters parameters.json \
  --name aks-baseline-deployment-update
```

## Cleanup

To delete all resources:

```bash
# Delete the resource group (this will delete all resources)
az group delete \
  --name rg-aks-baseline-prod \
  --yes \
  --no-wait
```

**Warning**: This will permanently delete all resources in the resource group.

## Troubleshooting

### Deployment Fails

1. Check deployment status:
   ```bash
   az deployment group show \
     --resource-group rg-aks-baseline-prod \
     --name aks-baseline-deployment
   ```

2. View deployment operations:
   ```bash
   az deployment operation group list \
     --resource-group rg-aks-baseline-prod \
     --name aks-baseline-deployment
   ```

### ACR Name Already Exists

If you get an error about ACR name already being taken:
- ACR names must be globally unique
- Use a different name in your parameters file
- Try adding a unique suffix (e.g., company name or random string)

### Insufficient Quota

If deployment fails due to quota:
- Check your subscription quotas in Azure Portal
- Request quota increase if needed
- Try a different region with available capacity

### Cannot Connect to Cluster

If you cannot connect after deployment:
1. Verify credentials:
   ```bash
   az aks get-credentials \
     --resource-group rg-aks-baseline-prod \
     --name aks-baseline-prod \
     --overwrite-existing
   ```

2. Check cluster status:
   ```bash
   az aks show \
     --resource-group rg-aks-baseline-prod \
     --name aks-baseline-prod \
     --query provisioningState
   ```

3. Verify network connectivity (especially if using private cluster)

## Bicep-Specific Notes

### Differences from Terraform

- Bicep uses native Azure resource types
- Parameter syntax differs from Terraform variables
- Bicep has built-in validation and IntelliSense
- Deployment is done through Azure Resource Manager

### Bicep Best Practices

- Use parameter decorators for validation
- Leverage Bicep modules for reusability
- Use symbolic names for resources
- Enable linting in your editor
- Test with `what-if` before deploying

## Additional Resources

- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [AKS Bicep Samples](https://learn.microsoft.com/en-us/azure/aks/learn/quick-kubernetes-deploy-bicep)
- [Azure CLI Reference](https://learn.microsoft.com/en-us/cli/azure/)
- [AKS Best Practices](https://learn.microsoft.com/en-us/azure/aks/best-practices)