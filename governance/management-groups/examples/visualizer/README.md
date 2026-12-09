# Scheduled Azure Governance Visualizer report

This example reports the starter’s **Workloads** management group, its descendant management groups and their subscriptions. A private GitHub Actions job exchanges its environment identity for a short-lived Azure token, reads the expanded hierarchy from Azure Resource Manager, renders it and retains the two files for seven days. The Markdown uses Azure Governance Visualizer 6.7.4’s hierarchy aggregation and Mermaid renderer. The standalone HTML table contains the original resource IDs and has no network dependencies. [Architecture Center guidance](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/azure-governance-visualizer-accelerator) · [Visualizer release](https://github.com/JulianHayward/Azure-MG-Sub-Governance-Reporting/releases/tag/6.7.4) · [Management Groups GET](https://learn.microsoft.com/en-us/rest/api/managementgroups/management-groups/get?view=rest-managementgroups-2020-05-01)

## Configure the private repository

1. Keep this starter at `governance/management-groups` in the repository that will own the report. Copy `governance-report.yml` to its `.github/workflows/` directory on the default branch.
2. Create the GitHub environment `governance-report` and limit deployments to your protected default branch. Only trusted maintainers should be able to change that branch, the workflow or the environment. The workflow checks repository visibility before sign-in. People with repository read access can download its artifacts.
3. Choose one infrastructure variant and supply an existing resource group for the user-assigned identity. The deployer needs management group and role-assignment permissions plus permission to manage the identity and its federated credential. Use the exact case of the GitHub owner and repository in the configuration.

Terraform accepts this block in the starter’s tfvars file. The resource group belongs to the configured provider subscription.

```hcl
governance_visualizer = {
  repository          = "example/private-governance"
  resource_group_name = "rg-governance-identities"
}
```

For the Bicep tenant deployment, pass the equivalent object in a parameter file with an identity resource group subscription and location. Use your own values.

```bicep
using '../../bicep/main.bicep'

param governanceVisualizer = {
  repository: 'example/private-governance'
  subscriptionId: '00000000-0000-0000-0000-000000000001'
  resourceGroupName: 'rg-governance-identities'
  location: 'eastus'
}
```

4. Set the following variables in the `governance-report` GitHub environment.

| Variable | Value |
| --- | --- |
| `AZURE_CLIENT_ID` | Terraform output `visualizer_client_id` or Bicep output `visualizerClientId` |
| `AZURE_TENANT_ID` | Tenant that owns the management group |
| `WORKLOADS_MANAGEMENT_GROUP_ID` | Management group name, for example `mg-contoso-workloads` |

5. Run the workflow manually from the protected branch to validate federation, role propagation and report scope. Subsequent runs start at 05:17 UTC on Mondays. Download the run artifact and compare the group and subscription counts with the same subtree in Azure. For the Markdown hierarchy, use a viewer that supports Mermaid. The HTML inventory opens locally.

The identity has built-in Reader on the Workloads group and its descendants. One ARM request selects the root with `$expand=children&$recurse=true`. This workflow supports Azure public cloud and uses the upstream hierarchy renderer directly. The Architecture Center’s full tenant policy, RBAC and security analysis uses additional permissions. Its Microsoft Entra–protected App Service report portal is a separate deployment. [Upstream full-deployment guidance](https://github.com/JulianHayward/Azure-MG-Sub-Governance-Reporting/blob/6.7.4/setup.md)

## Run the fixture test

From this directory in PowerShell 7.2 or later, clone the release outside the starter. The generator verifies the exact commit and checks its renderer files for local changes. With the checkout available, the test runs offline.

```powershell
git clone --branch 6.7.4 --depth 1 https://github.com/JulianHayward/Azure-MG-Sub-Governance-Reporting.git ../govviz-upstream
./tests/Test-HierarchyReport.ps1 -VisualizerPath ../govviz-upstream
```

The fixture exercises nested and empty groups, the subscription total, escaped display names, the scope boundary and invalid or repeated IDs. A stub verifies the scheduled collector’s read-only Azure CLI request. For a local preview, pass `-InputFile ./tests/hierarchy.json` to `New-HierarchyReport.ps1` with `-ManagementGroupId mg-contoso-workloads`, `-VisualizerPath` and an output directory outside the repository.
