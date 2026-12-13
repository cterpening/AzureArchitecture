# Azure Arc data controller

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Deploy a directly connected Azure Arc data controller to a prepared Arc-enabled Kubernetes cluster. Terraform and Bicep use the stable `Microsoft.AzureArcData/dataControllers@2026-01-01` API and the Kubernetes profile for your cluster. Azure Arc-enabled SQL Managed Instance can use the controller in a subsequent deployment. Azure Arc-enabled PostgreSQL retired on July 14, 2025. Indirect connectivity for Arc-enabled SQL Managed Instance retired in September 2025. [Controller API](https://learn.microsoft.com/en-us/azure/templates/microsoft.azurearcdata/2026-01-01/datacontrollers) · [Release notes](https://learn.microsoft.com/en-us/azure/azure-arc/data/release-notes)

## Prepare the cluster inputs

1. Use a supported, connected Kubernetes cluster with the custom locations feature enabled. Install the `microsoft.arcdataservices` extension and associate it with a custom location and Kubernetes namespace. Confirm the cluster has the required outbound access, node capacity, storage classes and any private registry pull secret. Use the subscription, resource group and Azure region of the cluster for the controller. [Direct-mode prerequisites](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-data-controller-direct-prerequisites) · [Direct-mode quickstart](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-complete-managed-instance-directly-connected)
2. Confirm the extension's system-assigned identity has the permissions from extension onboarding for resource synchronization and usage reporting. Automatic metric upload also requires Monitoring Metrics Publisher on the resource group. The deploying principal needs to read the custom location, deploy the controller and, when monitoring is enabled, create the workspace and list its shared keys. [Direct-mode deployment](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-data-controller-direct-azure-portal) · [Metric upload permissions](https://learn.microsoft.com/en-us/azure/azure-arc/data/upload-metrics)
3. Generate a profile with the installed Azure CLI `arcdata` extension. Select the profile appropriate to the cluster, then review the Kubernetes service type, volume sizes, data/log storage classes, resource requests and limits. The profile must contain Kubernetes secret **names** wherever pull credentials are needed. [Customize a deployment profile](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-custom-configuration-template) · [Storage configuration](https://learn.microsoft.com/en-us/azure/azure-arc/data/storage-configuration)

The following PowerShell 7 commands expect `$rg`, `$cluster`, `$customLocation` and `$extension` to contain names from your installation. Set `$inputsDir` to an existing directory outside the checkout. Substitute your profile for the AKS example.

```powershell
az arcdata dc config init --source azure-arc-aks-premium-storage --path "$inputsDir/control"
az customlocation show -g $rg -n $customLocation -o json | Set-Content -Encoding utf8 "$inputsDir/custom.json"
az k8s-extension show -g $rg --cluster-type connectedClusters --cluster-name $cluster -n $extension -o json | Set-Content -Encoding utf8 "$inputsDir/extension.json"

$inputArgs = @('--custom-location', "$inputsDir/custom.json", '--extension', "$inputsDir/extension.json", '--control', "$inputsDir/control/control.json")
```

The local helper checks that the custom location and extension reached `Succeeded` and refer to the same cluster. It reads the image configuration from the extension. When the extension omits `systemDefaultValues.image`, look up the public MCR image tag paired with **the installed extension version** and append `@('--mcr-image-tag', $matchedTag)` to `$inputArgs`. [Arc component version table](https://learn.microsoft.com/en-us/azure/azure-arc/data/version-log)

## Plan and deploy

Run one implementation against the existing custom location's resource group. Both default to automatic logs and metrics. Set `enable_monitoring` or `enableMonitoring` to false to skip both uploads and the workspace. Set `log_retention_days` or `logRetentionDays` to control workspace retention.

**Terraform** requires 1.7 or later and AzureRM 3.x. Generate the JSON inputs, review the plan and apply it to the same subscription as the cluster.

```powershell
python prepare_inputs.py @inputArgs --format terraform | Set-Content -Encoding utf8 "$inputsDir/arc.tfvars.json"
terraform -chdir=terraform init
terraform -chdir=terraform plan "-var-file=$inputsDir/arc.tfvars.json" "-out=$inputsDir/arc.tfplan"
terraform -chdir=terraform apply "$inputsDir/arc.tfplan"
```

**Bicep** accepts the same artifacts through an ARM parameters file.

```powershell
python prepare_inputs.py @inputArgs --format bicep | Set-Content -Encoding utf8 "$inputsDir/arc.parameters.json"
az deployment group what-if -g $rg --template-file bicep/main.bicep --parameters "@$inputsDir/arc.parameters.json"
az deployment group create -g $rg --template-file bicep/main.bicep --parameters "@$inputsDir/arc.parameters.json"
```

Check the ARM provisioning state with `az arcdata dc list -g $rg -o table`. Confirm the Kubernetes controller reaches `Ready` with `kubectl get datacontrollers -n <custom-location-namespace>`. Check pod scheduling, volume binding and image pulls in that namespace if it stalls. When monitoring is enabled, confirm log ingestion and Azure Monitor metrics independently. [Direct CLI deployment](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-data-controller-direct-cli) · [Upload logs](https://learn.microsoft.com/en-us/azure/azure-arc/data/upload-logs)

## Local validation

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
python -m unittest discover -s tests
python bicep/tests/validate.py --bicep bicep
```

The local Terraform plans and Bicep snapshots use a synthetic custom location, a reserved test registry and example storage classes. They check both monitoring configurations, profile preservation and invalid inputs. The tests do not contact Azure or start a Kubernetes controller. Cluster readiness, release compatibility, role assignments and successful telemetry ingestion require an existing installation.

See [architecture and operations](ARCHITECTURE.md) for cost, upgrades and teardown.

## SQL Managed Instance disaster recovery

Deploy a controller at each of two sites and use the [managed instance recovery workflow](disaster-recovery/README.md) to create two Business Critical instances, configure their distributed availability group and test a planned failover. Both native templates return site coordinates for the workflow.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.AzureArcData/dataControllers.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.AzureArcData/dataControllers.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
