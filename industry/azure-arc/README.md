# Azure Arc Hybrid Management

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Reference implementation of Azure Arc hybrid management, enabling unified governance, monitoring, and operations across on-premises servers and Kubernetes clusters from the Azure control plane.

## Architecture Overview

```
On-Premises / Edge                    Azure (Management Plane)
─────────────────────                 ──────────────────────────────────────────
  Linux/Windows Servers  ──Arc──────► Resource Group
  Kubernetes Clusters    ──Arc──────►   ├── Log Analytics Workspace
                                        │     ├── VM Insights
                                        │     ├── Change Tracking
                                        │     └── Update Management
                                        ├── Azure Automation Account
                                        ├── Key Vault
                                        ├── Azure Policy Initiative
                                        ├── Arc-enabled Server resources
                                        │     └── MMA / Dependency extensions
                                        └── Arc-enabled Kubernetes clusters
                                              ├── Container Insights extension
                                              └── Flux v2 (GitOps)
```

## What This Deploys

| Resource | Purpose |
|---|---|
| Log Analytics Workspace | Central telemetry sink for all Arc-connected resources |
| VM Insights solution | Performance and dependency mapping for Arc servers |
| Change Tracking solution | Inventory and change detection for Arc servers |
| Update Management solution | Patch orchestration for Arc servers |
| Azure Automation Account | Runbooks and update schedules |
| Key Vault | Secrets for Arc agent credentials and extensions |
| User-Assigned Managed Identity | Least-privilege identity for Arc onboarding scripts |
| Azure Policy initiative | "Configure Azure Arc-enabled machines" governance baseline |
| Arc Machine resources | Azure representation of connected on-premises servers |
| Arc Kubernetes resources | Azure representation of connected Kubernetes clusters |
| Container Insights extension | Kubernetes monitoring forwarded to Log Analytics |
| Flux v2 GitOps configuration | Declarative application delivery to Arc-enabled clusters |

## Prerequisites

- Azure subscription with Contributor access
- Terraform >= 1.5 or Azure CLI with Bicep
- On-premises machines with outbound HTTPS (port 443) to Azure endpoints
- For Arc Kubernetes: `kubectl` access to the target cluster
- Azure CLI: `az connectedk8s` extension installed

## Onboarding Servers

### Linux

```bash
# Download and run the onboarding script from Azure portal, or use the CLI:
az connectedmachine onboard \
  --resource-group rg-<project>-<env> \
  --tenant-id <tenant-id> \
  --subscription-id <subscription-id> \
  --location eastus2

# After onboarding, import the machine into Terraform state:
terraform -chdir=terraform import \
  'azurerm_arc_machine.servers["srv-web-01"]' \
  /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.HybridCompute/machines/srv-web-01
```

### Windows (PowerShell)

```powershell
# Download the installation package
Invoke-WebRequest -Uri https://aka.ms/AzureConnectedMachineAgent -OutFile AzureConnectedMachineAgent.msi

# Install
msiexec /i AzureConnectedMachineAgent.msi /l*v installationlog.txt /qn

# Connect to Azure Arc
& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" connect `
  --resource-group "rg-<project>-<env>" `
  --tenant-id "<tenant-id>" `
  --location "eastus2" `
  --subscription-id "<subscription-id>" `
  --cloud "AzureCloud"
```

## Onboarding Kubernetes Clusters

```bash
# Install the connectedk8s CLI extension
az extension add --name connectedk8s

# Connect the cluster (requires kubectl context pointing to the cluster)
az connectedk8s connect \
  --name k8s-onprem-01 \
  --resource-group rg-<project>-<env>

# Import into Terraform state
terraform -chdir=terraform import \
  'azurerm_arc_kubernetes_cluster.clusters["k8s-onprem-01"]' \
  /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Kubernetes/connectedClusters/k8s-onprem-01
```

## Deployment

### Terraform

```bash
cd industry/azure-arc
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars with your values

terraform -chdir=terraform init
terraform -chdir=terraform fmt
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=arc.tfplan
terraform -chdir=terraform apply arc.tfplan
```

### Bicep

```bash
cd industry/azure-arc

az group create \
  --name rg-myarc-dev \
  --location eastus2

az deployment group what-if \
  --resource-group rg-myarc-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myarc environment=dev

az deployment group create \
  --resource-group rg-myarc-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myarc environment=dev
```

## GitOps (Flux v2)

When `enable_gitops = true` and a `gitops_repo_url` is set, Flux v2 is configured on each Arc-enabled Kubernetes cluster. Flux will:

1. Clone the specified repository branch
2. Apply all Kubernetes manifests found at `gitops_repo_path`
3. Reconcile every 60 seconds
4. Prune resources removed from the repository

### Repository Structure Example

```
clusters/
├── base/
│   ├── namespace.yaml
│   └── network-policies.yaml
└── apps/
    ├── app1/
    │   ├── deployment.yaml
    │   └── service.yaml
    └── app2/
        ├── deployment.yaml
        └── service.yaml
```

## Azure Policy

The deployment assigns the built-in **"Configure Azure Arc-enabled machines"** initiative, which enforces:

- Log Analytics agent installed on Arc servers
- Dependency agent installed for VM Insights
- Azure Monitor agent deployed
- Change Tracking solution enabled
- Microsoft Defender for Cloud integration

A custom audit policy is also deployed to flag Arc servers without a monitoring agent.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.49 | $14.83 | $177.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Resource | Pricing Model |
|---|---|
| Log Analytics | Per GB ingested + retention (free tier: 5 GB/month) |
| Azure Automation | Per runbook minute + DSC node hours |
| Key Vault | Per operation |
| Azure Policy | Free for built-in policies |
| Arc-enabled servers | Free (Azure management plane) |
| Arc-enabled Kubernetes | Free for first 6 vCores; $0.046/vCore/hour after |

## CAF Alignment

| Control | Implementation |
|---|---|
| Naming | `rg-`, `law-`, `kv-`, `aa-` prefixes with project + environment tokens |
| Tagging | environment, application, workload, managed_by, owner, cost_center, data_class |
| Identity | Managed identity for Arc onboarding; RBAC on Key Vault |
| Monitoring | Log Analytics with VM Insights, Change Tracking, Update Management |
| Policy | Built-in Arc governance initiative + custom audit policies |
| Secrets | Key Vault with RBAC authorization; no shared keys in code |

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/azure-arc/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/kubernetes-configuration/flux-configuration 0.3.8](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kubernetes-configuration/flux-configuration/0.3.8/avm/res/kubernetes-configuration/flux-configuration).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Kubernetes/connectedClusters, Microsoft.KubernetesConfiguration/extensions.
