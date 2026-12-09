# Architecture and operations

The resource group, registered Kubernetes cluster, installed data services extension and custom location belong to the cluster operator. The custom location maps the ARM deployment to its release namespace. Both IaC implementations read that namespace from the existing custom location at deployment time. Microsoft’s direct-connect flow creates a controller custom resource there. The cluster extension reconciles it and the controller manages the Kubernetes state for subsequent data services. [Direct-connect deployment](https://learn.microsoft.com/en-us/azure/azure-arc/data/create-data-controller-direct-azure-portal)

| Input or resource | How it is used |
| --- | --- |
| Full custom location ARM ID | Supplies `extendedLocation.name`. Its subscription and resource group define the deployment scope. |
| Kubernetes `control.json` | Supplies the `k8sRaw` API version and spec, including storage, sizing, services, security settings and secret references. |
| Extension-aligned Docker properties | Pin the registry, repository, tag and pull policy to the installation. |
| Controller | Binds the profile to the live namespace, direct connection, subscription, resource group, region and controller display name. |
| Optional Log Analytics workspace | ARM reads the workspace customer GUID and shared key at deployment. The controller uploads logs using this configuration. Metrics use the extension identity. The workspace key is never emitted as a template output. |

The stable API also describes imported Kubernetes registration fields. The direct creation path supplies `k8sRaw` and a custom location. Registration artifacts such as an on-premises signing certificate pertain to other lifecycle operations. Microsoft removed built-in Grafana and OpenSearch dashboards in 2025. New deployments use the Azure Monitor integrations and require no dashboard passwords here. [ARM resource definition](https://learn.microsoft.com/en-us/azure/templates/microsoft.azurearcdata/2026-01-01/datacontrollers) · [Release notes](https://learn.microsoft.com/en-us/azure/azure-arc/data/release-notes)

## Identity, costs and state

The existing cluster extension uses its system-assigned identity for synchronization and metric upload. The Terraform path retains the older starter's optional user-assigned identity for installations that used it separately. The controller uses the extension identity. An operator with access to the workspace shared key can submit logs. Protect the Terraform backend and plan files because the AzureRM workspace provider may store workspace keys in state. Keep real input exports, credentials and generated deployment files outside source control. [Azure Monitor metric uploads](https://learn.microsoft.com/en-us/azure/azure-arc/data/upload-metrics)

Budget for the Kubernetes nodes and persistent volumes, any load balancer selected by the profile, cloud network traffic and Log Analytics ingestion and retention. SQL Managed Instance has separate licensing and billing if added later. Region support, controller compatibility and costs depend on the actual cluster. [Arc pricing](https://azure.microsoft.com/en-us/pricing/details/azure-arc/) · [Azure Monitor pricing](https://azure.microsoft.com/en-us/pricing/details/monitor/)

## Update and decommission

Before updating an existing state, confirm its deployment, workspace and optional identity are in the selected resource group. Terraform relinquishes its previous resource-group ownership using a `removed` block with `destroy = false`. Review any proposed workspace or identity replacement if switching resource groups or region. Back up state and follow the supported Arc upgrade sequence. Regenerate parameters with the updated extension and compatible controller image. [Upgrade Arc data services](https://learn.microsoft.com/en-us/azure/azure-arc/data/upgrade-overview)

Review any database instances and backups before retiring the controller. Remove dependent data services using the supported Arc procedures, then delete the controller and confirm the Kubernetes custom resource and owned workloads are gone. Review persistent volumes and reclaim policies, workspace retention, and any independent use of the legacy identity before deleting starter-owned monitoring resources. Preserve the shared cluster, namespace dependencies, custom location and resource group. Deleting a Bicep deployment record alone leaves its resources in place. [Delete a data controller](https://learn.microsoft.com/en-us/azure/azure-arc/data/uninstall-azure-arc-data-controller)
