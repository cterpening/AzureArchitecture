# AKS Baseline - CAF Integration Guide

**Status**: ✅ CAF-Compliant Architecture Ready

## Architecture Overview

This integration guide provides step-by-step instructions for deploying a secure, highly available Kubernetes cluster on Azure following Cloud Adoption Framework (CAF) best practices with production-grade networking, security, and monitoring.

```
AKS Baseline Architecture (CAF-Compliant):

Cluster Control Plane:
├─ Azure Kubernetes Service (AKS)
│  ├─ Kubernetes 1.28+
│  ├─ 3 control plane replicas (HA)
│  ├─ Managed by Azure (no operational overhead)
│  ├─ System node pool (system components)
│  └─ User node pools (workload)

Networking Layer:
├─ Virtual Network (VNet)
│  ├─ 10.0.0.0/8 address space
│  ├─ Subnet for AKS cluster (10.1.0.0/16)
│  ├─ Subnet for ingress (10.2.0.0/24)
│  ├─ Subnet for app gateway (10.3.0.0/24)
│  └─ NSGs for each subnet
├─ Network Policies (Calico)
│  ├─ Pod-to-pod communication rules
│  ├─ Namespace isolation
│  └─ Ingress/egress policies
├─ Ingress Controller (NGINX)
│  ├─ Public/Internal load balancers
│  ├─ TLS termination
│  └─ Rate limiting

Identity & Access:
├─ Azure AD integration
│  ├─ RBAC with AD groups
│  ├─ Pod managed identity
│  └─ Workload identity
├─ API Server Access Control
│  ├─ Authorized IP ranges
│  ├─ Private cluster option
│  └─ Service principals

Security Layer:
├─ Pod Security Standards
│  ├─ Restricted policies
│  ├─ Network policies
│  └─ RBAC enforcement
├─ Container Registry
│  ├─ Azure Container Registry (ACR)
│  ├─ Image scanning (Trivy/Defender)
│  ├─ Signed images
│  └─ Network rules
├─ Key Management
│  ├─ Azure Key Vault
│  ├─ Secrets CSI driver
│  ├─ Encryption at rest
│  └─ Managed identity

Storage:
├─ Persistent Volumes
│  ├─ Azure Managed Disks
│  ├─ Premium SSD for production
│  └─ Standard for non-critical
├─ Persistent Volume Claims
│  ├─ Storage classes
│  ├─ Snapshots
│  └─ Backup/restore

Monitoring & Logging:
├─ Container Insights
│  ├─ Node metrics
│  ├─ Pod metrics
│  ├─ Container performance
│  └─ Alerts
├─ Log Analytics
│  ├─ Kubelet logs
│  ├─ API server logs
│  ├─ Audit logs
│  └─ Application logs
├─ Application Insights
│  ├─ Distributed tracing
│  ├─ Custom metrics
│  └─ Dependency tracking
```

## Modules Integrated

### 1. Network Security Module
- VNet with 3 subnets (cluster, ingress, app gateway)
- Network Security Groups with deny-by-default rules
- Network Policies for pod-level segmentation
- Service endpoints for Azure PaaS
- Private endpoints for secure connections

### 2. Pod Security & RBAC
- Pod Security Standards (restricted policy)
- Azure AD integration for RBAC
- Service accounts with managed identities
- Workload identity federation
- Cluster admin separation

### 3. Container Registry Security
- Azure Container Registry with network rules
- Image scanning and vulnerability assessment
- Image signing and verification
- Managed identity for image pulls
- Soft delete for accidental deletions

### 4. Key Vault Integration
- Secrets CSI driver for automatic rotation
- Application configuration storage
- SSL certificates for ingress
- Database credentials
- API keys and tokens

## Prerequisites

```bash
# Required Azure CLI version
az --version  # 2.40+

# Required kubectl version
kubectl version --client  # 1.28+

# Required permissions
# - Azure Kubernetes Service Contributor
# - Network Contributor
# - Container Registry Contributor
# - Key Vault Administrator
# - Virtual Machine Contributor

# Optional: Helm 3.x for package management
helm version
```

## Deployment Steps

### Step 1: Create Resource Group

```bash
az group create \
  --name rg-aks-prod-eastus \
  --location eastus
```

### Step 2: Deploy with Bicep

```bash
az deployment group create \
  --resource-group rg-aks-prod-eastus \
  --template-file bicep/main.bicep \
  --parameters \
    projectName="aks" \
    environment="prod" \
    location="eastus" \
    kubernetesVersion="1.28" \
    systemNodeCount=3 \
    systemNodeVmSize="Standard_D4s_v3" \
    userNodeCount=3 \
    userNodeVmSize="Standard_D4s_v3" \
    networkPlugin="azure" \
    networkPolicy="calico" \
    enablePrivateCluster=false \
    enableAzureAD=true \
    enablePodIdentity=true \
    enableImageCleaner=true
```

### Step 3: Create Virtual Network

```bash
# Create VNet
az network vnet create \
  --resource-group rg-aks-prod-eastus \
  --name vnet-aks-prod \
  --address-prefix 10.0.0.0/8

# Create cluster subnet
az network vnet subnet create \
  --resource-group rg-aks-prod-eastus \
  --vnet-name vnet-aks-prod \
  --name subnet-cluster \
  --address-prefixes 10.1.0.0/16

# Create ingress subnet
az network vnet subnet create \
  --resource-group rg-aks-prod-eastus \
  --vnet-name vnet-aks-prod \
  --name subnet-ingress \
  --address-prefixes 10.2.0.0/24

# Create app gateway subnet
az network vnet subnet create \
  --resource-group rg-aks-prod-eastus \
  --vnet-name vnet-aks-prod \
  --name subnet-appgw \
  --address-prefixes 10.3.0.0/24
```

### Step 4: Create AKS Cluster

```bash
# Get subnet ID
SUBNET_ID=$(az network vnet subnet show \
  --resource-group rg-aks-prod-eastus \
  --vnet-name vnet-aks-prod \
  --name subnet-cluster \
  --query id \
  --output tsv)

# Create AKS cluster
az aks create \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus \
  --kubernetes-version 1.28 \
  --node-count 3 \
  --vm-set-type VirtualMachineScaleSets \
  --node-vm-size Standard_D4s_v3 \
  --vnet-subnet-id $SUBNET_ID \
  --network-plugin azure \
  --network-policy calico \
  --docker-bridge-address 172.17.0.1/16 \
  --service-cidr 10.254.0.0/16 \
  --dns-service-ip 10.254.0.10 \
  --enable-managed-identity \
  --enable-aad \
  --aad-admin-group-object-ids <ad-group-id> \
  --enable-pod-identity \
  --enable-pod-identity-with-kubenet \
  --enable-image-cleaner \
  --image-cleaner-interval-hours 48 \
  --enable-azure-rbac \
  --enable-cluster-autoscaling \
  --min-count 3 \
  --max-count 10
```

### Step 5: Create Container Registry

```bash
# Create ACR
az acr create \
  --resource-group rg-aks-prod-eastus \
  --name acr$(date +%s | md5sum | cut -c1-10) \
  --sku Premium \
  --location eastus

# Enable image scanning
az acr config content-trust update \
  --registry <acr-name> \
  --status Enabled

# Grant AKS access to ACR
CLUSTER_ID=$(az aks show \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus \
  --query id \
  --output tsv)

az role assignment create \
  --assignee-object-id $(az aks show \
    --resource-group rg-aks-prod-eastus \
    --name aks-prod-eastus \
    --query identity.principalId \
    --output tsv) \
  --role AcrPull \
  --scope /subscriptions/<sub-id>/resourceGroups/rg-aks-prod-eastus/providers/Microsoft.ContainerRegistry/registries/<acr-name>
```

### Step 6: Configure Network Policies

```bash
# Get cluster credentials
az aks get-credentials \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus

# Create network policy to deny all traffic by default
kubectl apply -f - << 'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
meta
  name: default-deny-ingress
  namespace: default
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
meta
  name: default-deny-egress
  namespace: default
spec:
  podSelector: {}
  policyTypes:
  - Egress
EOF
```

### Step 7: Install NGINX Ingress Controller

```bash
# Add Helm repo
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install NGINX ingress
helm install nginx-ingress ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.service.type=LoadBalancer \
  --set controller.metrics.enabled=true \
  --set controller.podAnnotations.prometheus\.io/scrape=true

# Wait for load balancer IP
kubectl get svc -n ingress-nginx
```

### Step 8: Configure Key Vault Integration

```bash
# Create Key Vault
az keyvault create \
  --name kv-aks-prod \
  --resource-group rg-aks-prod-eastus \
  --location eastus \
  --enable-purge-protection true \
  --enable-soft-delete true

# Install Secrets CSI driver
az aks enable-addons \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus \
  --addons azure-keyvault-secrets-provider

# Create SecretProvider class
kubectl apply -f - << 'EOF'
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
meta
  name: kv-provider
  namespace: default
spec:
  provider: azure
  parameters:
    usePodIdentity: "true"
    keyvaultName: kv-aks-prod
    objects: |
      array:
        - |{
          "objectName": "database-password",
          "objectType": "secret"
        }]
    tenantId: <tenant-id>
EOF
```

### Step 9: Deploy Container Insights Monitoring

```bash
# Enable Container Insights
az aks enable-addons \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus \
  --addons monitoring

# Create Log Analytics workspace
az monitor log-analytics workspace create \
  --resource-group rg-aks-prod-eastus 