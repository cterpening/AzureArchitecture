# Azure Kubernetes Service (AKS) Baseline Architecture

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
This implementation provides a baseline architecture for Azure Kubernetes Service (AKS) that follows Microsoft's recommended practices for production-ready Kubernetes clusters. It includes network isolation, security controls, monitoring, and scalability features suitable for enterprise workloads.

## Source

The optional [Flux GitOps companion](examples/gitops/README.md) deploys separately to the baseline cluster. It includes namespace-scoped staging and production overlays, a Git promotion and rollback workflow, and a real Flux reconciliation test.

The [Azure Firewall egress companion](firewall-egress/README.md) deploys an independent private cluster in a peered spoke. Its node subnet routes internet traffic through a hub firewall with separate rules for AKS platform endpoints and workload HTTPS destinations.

- Browse Index: https://learn.microsoft.com/en-us/azure/architecture/browse/
- Original Source Article: https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks
- Source Status: Implemented

## Classification
- Category: compute
- Implementation Status: implemented
- Solution Slug: `aks-baseline`

## Architecture Overview
The AKS baseline architecture implements a production-ready Kubernetes cluster with the following key characteristics:

- **Network Isolation**: Virtual network with dedicated subnets for AKS nodes and pods
- **Security**: Azure Active Directory integration, RBAC, network policies, and private cluster option
- **Monitoring**: Azure Monitor Container Insights for comprehensive observability
- **Scalability**: Cluster autoscaler and horizontal pod autoscaler support
- **High Availability**: Multi-zone deployment with availability zones
- **Ingress**: Application Gateway Ingress Controller (AGIC) or NGINX ingress
- **Container Registry**: Azure Container Registry (ACR) integration with managed identity

## Key Features
- Production-ready AKS cluster configuration
- Hub-spoke network topology support
- Azure CNI networking with network policies
- System and user node pools separation
- Managed identity for cluster and pod identity
- Azure Key Vault integration for secrets
- Azure Monitor and Log Analytics integration
- Azure Policy for Kubernetes governance
- Automatic cluster upgrades and node image updates

## Deployed Azure Resources

### Core Resources
- **Azure Kubernetes Service (AKS)**: Managed Kubernetes cluster
- **Virtual Network**: Isolated network for AKS resources
- **Subnets**: Separate subnets for system nodes, user nodes, and pods
- **Azure Container Registry (ACR)**: Private container image registry
- **Log Analytics Workspace**: Centralized logging and monitoring
- **Managed Identity**: System-assigned and user-assigned identities

### Optional Resources
- **Application Gateway**: Layer 7 load balancer and ingress controller
- **Azure Key Vault**: Secrets and certificate management
- **Azure Policy**: Governance and compliance enforcement
- **Azure Firewall**: Network security and egress filtering
- **Azure Bastion**: Secure administrative access

## Prerequisites
- Azure subscription with appropriate permissions
- Azure CLI (version 2.50.0 or later)
- kubectl (version 1.27 or later)
- Terraform (version 1.5.0 or later) OR Azure Bicep CLI
- Sufficient Azure quota for AKS resources
- Understanding of Kubernetes concepts

## Architecture Components

### AKS Cluster Configuration
- **Kubernetes Version**: AKS recommended version for the target region
- **Network Plugin**: Azure CNI for advanced networking
- **Network Policy**: Azure Network Policy or Calico
- **Load Balancer**: Standard SKU load balancer
- **Outbound Type**: Load balancer or user-defined routing

### Node Pools
- **System Node Pool**: Dedicated for system pods (3 nodes minimum)
  - VM Size: Standard_D4s_v3 or larger
  - OS Disk: 128 GB Premium SSD
  - Availability Zones: Enabled
- **User Node Pool**: Application workloads (3+ nodes)
  - VM Size: Configurable based on workload
  - Autoscaling: Enabled (min 3, max 10)
  - Availability Zones: Enabled

### Networking
- **Virtual Network**: /16 address space
- **AKS Subnet**: /22 for nodes (1024 IPs)
- **Pod Subnet**: /20 for pods (4096 IPs)
- **Service CIDR**: 10.0.0.0/16 (internal cluster services)
- **DNS Service IP**: 10.0.0.10

### Security
- **Azure AD Integration**: Enabled for RBAC
- **Managed Identity**: System-assigned for cluster operations
- **Pod Identity**: User-assigned for application workloads
- **Network Security Groups**: Applied to subnets
- **Private Cluster**: Optional (API server not publicly accessible)
- **Authorized IP Ranges**: Configurable for API server access

### Monitoring and Logging
- **Container Insights**: Enabled for cluster monitoring
- **Log Analytics**: Centralized log collection
- **Metrics**: Prometheus-compatible metrics
- **Alerts**: Configurable alerts for cluster health

## Configuration Options

### Terraform Variables
Key configuration parameters in `terraform/variables.tf`:

```hcl
cluster_name              # AKS cluster name
location                  # Azure region
resource_group_name       # Resource group name
kubernetes_version        # Kubernetes version
system_node_count         # System node pool size
user_node_count_min       # User node pool minimum
user_node_count_max       # User node pool maximum
vm_size_system            # System node VM size
vm_size_user              # User node VM size
enable_private_cluster    # Private cluster option
enable_azure_policy       # Azure Policy add-on
enable_key_vault_secrets  # Key Vault secrets provider
network_plugin            # azure or kubenet
network_policy            # azure, calico, or none
```

### Bicep Parameters
Equivalent parameters in `bicep/parameters.json`:

```json
{
  "clusterName": "aks-baseline",
  "location": "eastus",
  "systemNodeCount": 3,
  "userNodeCountMin": 3,
  "userNodeCountMax": 10,
  "enablePrivateCluster": false,
  "enableAzurePolicy": true
}
```

## Deployment Instructions

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd compute/aks-baseline
   terraform -chdir=terraform init
   ```

2. **Configure Variables**:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform/terraform.tfvars with your values
   ```

3. **Plan Deployment**:
   ```bash
   terraform -chdir=terraform plan -out=tfplan
   ```

4. **Apply Configuration**:
   ```bash
   terraform -chdir=terraform apply tfplan
   ```

5. **Get Cluster Credentials**:
   ```bash
   az aks get-credentials --resource-group <rg-name> --name <cluster-name>
   ```

### Using Bicep

See [bicep/README.md](bicep/README.md) for Bicep-specific deployment instructions.

## Post-Deployment Configuration

### Connect to Cluster
```bash
# Get credentials
az aks get-credentials --resource-group <rg-name> --name <cluster-name>

# Verify connection
kubectl get nodes
kubectl get namespaces
```

### Deploy Sample Application
```bash
# Apply example manifests
kubectl apply -f examples/namespace.yaml
kubectl apply -f examples/deployment.yaml
kubectl apply -f examples/service.yaml
kubectl apply -f examples/ingress.yaml
```

### Configure Monitoring
```bash
# View Container Insights in Azure Portal
# Navigate to: AKS Cluster > Monitoring > Insights

# Query logs in Log Analytics
# Navigate to: Log Analytics Workspace > Logs
```

## Security Considerations

### Identity and Access
- Use Azure AD integration for cluster authentication
- Implement RBAC with least privilege principle
- Use managed identities instead of service principals
- Enable pod identity for application-level access
- Rotate credentials regularly

### Network Security
- Use Azure CNI with network policies
- Implement network segmentation with NSGs
- Consider private cluster for sensitive workloads
- Use Azure Firewall for egress filtering
- Restrict API server access with authorized IP ranges

### Container Security
- Scan container images for vulnerabilities
- Use Azure Container Registry with private endpoints
- Implement pod security policies or standards
- Enable Azure Policy for Kubernetes
- Use secrets management with Azure Key Vault

### Compliance
- Enable Azure Policy for governance
- Implement resource tagging strategy
- Use Azure Security Center for recommendations
- Enable audit logging for compliance
- Regular security assessments

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.71 | $934.24 | $11,210.83 |
| Including example usage | $31.17 | $948.04 | $11,376.43 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Compute Costs
- **AKS Control Plane**: Free (managed by Azure)
- **Worker Nodes**: Pay for VM instances
  - System pool: ~$200-400/month (3x D4s_v3)
  - User pool: Variable based on autoscaling
- **Availability Zones**: No additional cost

### Storage Costs
- **OS Disks**: Premium SSD pricing per node
- **Persistent Volumes**: Based on storage class used
- **Container Registry**: Basic/Standard/Premium tiers

### Networking Costs
- **Load Balancer**: Standard SKU pricing
- **Outbound Data Transfer**: Per GB charges
- **Application Gateway**: If used for ingress

### Monitoring Costs
- **Log Analytics**: Data ingestion and retention
- **Container Insights**: Included with Log Analytics
- **Metrics**: Prometheus metrics storage

### Cost Optimization Tips
- Use cluster autoscaler to scale down during off-hours
- Right-size node VM SKUs based on workload
- Use spot instances for non-critical workloads
- Implement pod resource requests and limits
- Use Azure Hybrid Benefit if applicable
- Monitor and optimize Log Analytics data ingestion

**Estimated Monthly Cost**: $500-2000+ depending on configuration and usage

## Operational Considerations

### Cluster Maintenance
- **Automatic Upgrades**: Configure maintenance windows
- **Node Image Updates**: Enable automatic node image upgrades
- **Kubernetes Version**: Stay within N-2 supported versions
- **Backup**: Implement backup strategy for persistent data
- **Disaster Recovery**: Multi-region deployment for critical workloads

### Monitoring and Alerting
- Configure alerts for:
  - Node health and resource utilization
  - Pod failures and restarts
  - API server availability
  - Cluster autoscaler events
  - Security policy violations
- Set up dashboards for key metrics
- Implement log aggregation and analysis

### Scaling
- **Cluster Autoscaler**: Automatically adds/removes nodes
- **Horizontal Pod Autoscaler**: Scales pods based on metrics
- **Vertical Pod Autoscaler**: Adjusts pod resource requests
- **Node Pool Scaling**: Manual or automatic scaling per pool

### Troubleshooting
- Use `kubectl` for cluster inspection
- Check Container Insights for performance issues
- Review Log Analytics for error patterns
- Use Azure Monitor for infrastructure metrics
- Enable diagnostic settings for detailed logs

## Known Gaps

### Current Limitations
- Basic implementation without advanced networking features
- No multi-region deployment configuration
- Limited disaster recovery automation
- No GitOps integration (Flux/ArgoCD)
- No service mesh implementation (Istio/Linkerd)
- No advanced observability (Prometheus/Grafana)

### Not Included
- Application-specific configurations
- CI/CD pipeline integration
- Certificate management automation
- Advanced ingress configurations
- Custom monitoring dashboards
- Backup and restore procedures

## Next Steps

### Enhancements
1. Add Application Gateway Ingress Controller
2. Implement Azure Key Vault CSI driver
3. Add Azure Policy definitions
4. Configure pod identity examples
5. Add Helm chart examples
6. Implement GitOps with Flux
7. Add service mesh integration
8. Create multi-region deployment variant

### Related Patterns
- **Microservices on AKS**: Application architecture patterns
- **AKS Secure Baseline**: Enhanced security configuration
- **AKS Multi-Region**: High availability across regions
- **AKS with Azure DevOps**: CI/CD integration
- **AKS with Service Mesh**: Advanced traffic management

## Additional Resources
- [AKS Best Practices](https://learn.microsoft.com/en-us/azure/aks/best-practices)
- [AKS Production Baseline](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks)
- [AKS Security Best Practices](https://learn.microsoft.com/en-us/azure/aks/security-best-practices)
- [AKS Networking Concepts](https://learn.microsoft.com/en-us/azure/aks/concepts-network)
- [AKS Monitoring](https://learn.microsoft.com/en-us/azure/aks/monitor-aks)

## Terraform Kubernetes version

Fresh clusters use the AKS recommended version for their region. To keep an explicit version on an existing cluster, set `kubernetes_version` to its supported version and review the plan before upgrading. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerservice-managedcluster 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-containerservice-managedcluster/azurerm/0.9.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/aks-baseline/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. AKS keeps its declared node pools with manual provisioning. Review the cluster and pool plans for replacement. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
