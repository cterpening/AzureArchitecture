# Batch Processing with Azure Batch

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

The [mainframe batch reconciliation example](mainframe-batch/README.md) moves one fixed-record COBOL computation to a managed-identity Batch task. Its local integration test compares COBOL and Blob results after process termination, concurrent restart and duplicate delivery.

This solution implements a scalable batch processing architecture using Azure Batch for running large-scale parallel and high-performance computing (HPC) workloads efficiently in the cloud. The architecture provides automatic scaling, job scheduling, and resource management for compute-intensive batch jobs.

**Source**: [Batch processing with Azure Batch](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/batch/batch-processing)

**Category**: Compute  
**Status**: Implemented

## Architecture

This implementation creates:

- **Azure Batch Account** for managing batch workloads
- **Batch Pools** with auto-scaling compute nodes
- **Storage Account** for input/output data and application packages
- **Key Vault** for secure credential management
- **Application Insights** for monitoring and diagnostics
- **Virtual Network** for secure network isolation
- **Container Registry** (optional) for containerized workloads
- **Log Analytics** for centralized logging

## Key Features

- **Auto-scaling**: Automatically scale compute nodes based on workload
- **Job Scheduling**: Queue and schedule batch jobs with dependencies
- **Parallel Processing**: Run tasks in parallel across multiple nodes
- **Container Support**: Run containerized workloads
- **Cost Optimization**: Pay only for compute resources used
- **Monitoring**: Comprehensive metrics and diagnostics

## Prerequisites

- Azure subscription with appropriate permissions
- Terraform >= 1.0 or Azure CLI with Bicep
- Understanding of batch processing concepts
- (Optional) Docker for containerized workloads

## Quick Start

### Terraform Deployment

```bash
# Navigate to the solution directory
cd compute/batch-processing-azure-batch/terraform

# Initialize Terraform
terraform init

# Review the planned changes
terraform plan

# Deploy the infrastructure
terraform apply

# View outputs
terraform output
```

### Bicep Deployment

```bash
# Navigate to the Bicep directory
cd compute/batch-processing-azure-batch/bicep

# Create resource group
az group create --name rg-batch-prod --location eastus

# Deploy using Azure CLI
az deployment group create \
  --resource-group rg-batch-prod \
  --template-file main.bicep \
  --parameters parameters.example.json

# View outputs
az deployment group show \
  --resource-group rg-batch-prod \
  --name main \
  --query properties.outputs
```

## Configuration

### Required Variables

Create a `terraform/terraform.tfvars` file based on `terraform/terraform.tfvars.example`:

```hcl
# Basic Configuration
location            = "eastus"
environment         = "prod"
project_name        = "batch-processing"

# Batch Configuration
batch_pool_vm_size  = "Standard_D2s_v3"
batch_pool_node_count_min = 0
batch_pool_node_count_max = 10

# Tags
tags = {
  Environment = "Production"
  ManagedBy   = "Terraform"
  CostCenter  = "Analytics"
}
```

### Pool Configuration Options

Both templates pair Canonical `ubuntu-24_04-lts:server:latest` with `batch.node.ubuntu 24.04` on Linux. Windows uses Windows Server 2022 Datacenter with `batch.node.windows amd64`. List supported image/agent pairs for your Batch account with `az batch pool supported-images list`. Existing Terraform pools using the previous Linux default require replacement when their image or agent changes. Drain active jobs first. If an existing `.tfvars` sets the retired 20.04 node agent explicitly, remove that override to select the OS default. [Microsoft’s Batch pool example](https://learn.microsoft.com/en-us/azure/batch/create-pool-extensions) · [Image discovery](https://learn.microsoft.com/en-us/azure/batch/batch-linux-nodes#list-of-virtual-machine-images)

- **VM Size**: Choose based on workload requirements (CPU, memory, GPU)
- **Node Count**: Set min/max for auto-scaling
- **OS**: Windows or Linux
- **Container Support**: Enable for Docker workloads

## Deployed Resources

### Core Resources
- Azure Batch Account
- Batch Pool(s) with compute nodes
- Storage Account for data and packages
- Key Vault for secrets
- Application Insights for monitoring

### Networking (Optional)
- Virtual Network for pool isolation
- Network Security Groups
- Private Endpoints for secure access

### Container Support (Optional)
- Azure Container Registry
- Container configuration for pools

## Batch Job Workflow

1. **Upload Data**: Upload input data to Storage Account
2. **Create Job**: Define job with tasks
3. **Submit Tasks**: Tasks are queued and distributed to nodes
4. **Process**: Nodes execute tasks in parallel
5. **Collect Results**: Output data written to Storage Account
6. **Monitor**: Track progress via Application Insights

## Use Cases

### Data Processing
- ETL pipelines
- Log file processing
- Data transformation

### Media Processing
- Video transcoding
- Image processing
- Audio conversion

### Scientific Computing
- Simulations
- Monte Carlo analysis
- Rendering

### Financial Services
- Risk calculations
- Portfolio analysis
- Fraud detection

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.39 | $11.79 | $141.46 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Primary Cost Drivers
- **Compute Nodes**: Charged per hour based on VM size
- **Storage**: Data storage and transactions
- **Networking**: Data transfer (especially egress)
- **Container Registry**: Storage and operations (if used)

### Cost Optimization
- Use auto-scaling to minimize idle nodes
- Use low-priority VMs for non-time-sensitive workloads (up to 80% savings)
- Choose appropriate VM sizes for workload
- Clean up completed jobs and data
- Use spot instances when possible

**Estimated Monthly Cost**: $100-$5,000+ depending on workload and scale

## Operational Considerations

### Job Management
- Monitor job progress and task completion
- Handle task failures and retries
- Manage job priorities and dependencies
- Clean up completed jobs

### Pool Management
- Configure auto-scaling formulas
- Monitor node health and availability
- Update pool configurations
- Manage application packages

### Performance Optimization
- Optimize task granularity
- Use task dependencies efficiently
- Leverage parallel execution
- Monitor and tune auto-scaling

### Security
- Use managed identities for authentication
- Store secrets in Key Vault
- Enable network isolation with VNet
- Use private endpoints for storage
- Implement RBAC for access control

## Monitoring and Diagnostics

### Key Metrics
- Pool utilization
- Task completion rate
- Task failures
- Node availability
- Queue depth

### Logging
- Task output logs
- Node logs
- Application logs
- Diagnostic logs to Log Analytics

### Alerts
- Pool scaling issues
- Task failures
- Node unavailability
- Storage quota exceeded

## Troubleshooting

### Common Issues

**Tasks Not Starting**
```bash
# Check pool status
az batch pool show --pool-id mypool --account-name mybatchaccount

# Check node status
az batch node list --pool-id mypool --account-name mybatchaccount
```

**Task Failures**
```bash
# View task details
az batch task show --job-id myjob --task-id mytask --account-name mybatchaccount

# Get task output
az batch task file download \
  --job-id myjob \
  --task-id mytask \
  --file-path stdout.txt \
  --destination ./stdout.txt \
  --account-name mybatchaccount
```

**Pool Scaling Issues**
```bash
# Check auto-scale evaluation
az batch pool autoscale evaluate \
  --pool-id mypool \
  --auto-scale-formula "$formula" \
  --account-name mybatchaccount
```

## Examples

See the `examples/` directory for:
- Sample batch job definitions
- Task scripts (Python, PowerShell)
- Auto-scaling formulas
- Container configurations
- Monitoring queries

## Best Practices

### Job Design
- Break work into appropriately-sized tasks
- Use task dependencies for workflows
- Implement retry logic for transient failures
- Clean up resources after completion

### Performance
- Use dedicated pools for consistent workloads
- Use auto-scale pools for variable workloads
- Optimize data transfer (minimize, parallelize)
- Use local SSD for temporary data

### Cost Management
- Use low-priority VMs when possible
- Set appropriate auto-scale min/max
- Monitor and optimize VM sizes
- Clean up unused resources

### Security
- Use managed identities
- Enable encryption at rest
- Use private endpoints
- Implement least privilege access
- Audit access and operations

## Known Limitations

- Pool creation can take several minutes
- Maximum pool size limits (varies by subscription)
- Low-priority VMs can be preempted
- Some VM sizes not available in all regions
- Container support requires specific pool configuration

## Next Steps

1. **Deploy Infrastructure**: Use Terraform or Bicep to deploy
2. **Upload Application**: Package and upload your batch application
3. **Create Job**: Define job and tasks
4. **Submit Tasks**: Queue tasks for processing
5. **Monitor**: Track progress and performance
6. **Optimize**: Tune auto-scaling and task configuration

## Additional Resources

- [Azure Batch Documentation](https://learn.microsoft.com/en-us/azure/batch/)
- [Batch Best Practices](https://learn.microsoft.com/en-us/azure/batch/best-practices)
- [Auto-scaling Formulas](https://learn.microsoft.com/en-us/azure/batch/batch-automatic-scaling)
- [Batch Pricing](https://azure.microsoft.com/en-us/pricing/details/batch/)

## Contributing

Contributions are welcome! Please ensure:
- Code follows Terraform/Bicep best practices
- Documentation is updated
- Security considerations are addressed
- Examples are tested and working

## License

This solution is provided as-is under the MIT License.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-batch-batchaccount 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-batch-batchaccount/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/batch-processing-azure-batch/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/batch/batch-account 0.12.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/batch/batch-account/0.12.1/avm/res/batch/batch-account). The Batch module retains service-managed encryption and StorageKeys for automatic storage when the original uses those defaults.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics`, `Capacity`, and `Transaction` through `enabled_metric`. Key Vault explicitly uses access policies. Check the parent storage account ARM ID for each container in the plan. The Premium registry still starts with its configured access policy. AzAPI manages the complete ACL after creation, including the Batch subnet rule and IP allowlist. Inspect that patch in the plan before applying. [Container Registry network rules](https://learn.microsoft.com/azure/container-registry/container-registry-vnet) [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
