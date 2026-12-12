# Verify Arc management of an on-premises SQL Server

This Windows pilot binds a SQL Server observation to its connected machine, the Microsoft SQL extension's runtime health, the discovered Arc SQL instance, and a recent Azure Policy result. The SQL extension discovers and owns the `Microsoft.AzureArcData/sqlServerInstances` resource. The templates assign an `auditIfNotExists` policy to the selected machine. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-arc-sql-server) · [Extension installation and discovery](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/connect-already-enabled)

## Connect the approved computer

Use a supported non-Azure Windows SQL Server, an existing resource group in a supported region, required outbound endpoints and a tenant identity authorized to onboard the machine. Register Microsoft.HybridCompute, Microsoft.GuestConfiguration, Microsoft.AzureArcData and Microsoft.PolicyInsights as required by your subscription. Install the signed Microsoft Connected Machine agent using your normal software distribution. The script targets one standalone computer and one named or default SQL instance. [Arc prerequisites and onboarding](https://learn.microsoft.com/en-us/azure/azure-arc/servers/prerequisites) · [SQL Server Arc prerequisites](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/prerequisites)

On that computer, use elevated PowerShell under an identity that can connect locally to SQL Server. Its TLS certificate must be trusted and valid for the name used by the client. `Get-SqlWitness.ps1` reads four `SERVERPROPERTY` values. `Connect-SqlHost.ps1` checks the computer and SQL instance identities before interactive Arc onboarding, reuses a matching registration, and reports a conflicting registration. Keep the emitted ARM ID and witness JSON for verification. If the SQL certificate is issued to a DNS name, use the matching name as described below.

```powershell
./Connect-SqlHost.ps1 -ApprovedComputer SQLPILOT -TenantId $tenant -SubscriptionId $sub -ResourceGroup rg-sql-pilot -Location eastus2 -InstanceName MSSQLSERVER -WitnessFile sql-witness.json
```

On an already registered host, you can refresh only the witness with `./Get-SqlWitness.ps1 -Server sqlpilot.corp.example -OutputFile sql-witness.json`. The user needs SQL connectivity and permission to read the reported metadata. Optional SQL authentication takes a PowerShell credential. The test certificate switch is intended for the loopback container.

## Apply the audit to this machine

For an existing or automatically installed SQL extension, omit `extension`. This leaves the machine's extension settings under their existing owner and checks the selected guest's inventory. To have IaC manage the extension, specify a license classification appropriate to your estate and all SQL instances you intend to exclude from discovery. SQL Server Server+CAL, free editions, active Software Assurance and pay-as-you-go have different entitlements and charges. The operator supplies the classification. Check actual licensing before installation and use one management owner. [Licensing and billing](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/manage-license-billing)

Native **Bicep** accepts the following optional parameter. Deploy the root Bicep template to its normal resource group. The selected Arc machine can belong to a different resource group in the same subscription.

```bicep
param arcSqlHost = {
  resourceGroupName: 'rg-sql-pilot'
  machineName: 'SQLPILOT'
  // Include only when this deployment owns the extension and LicenseOnly is correct.
  // extension: { licenseType: 'LicenseOnly', excludedInstances: ['OTHER_INSTANCE'] }
}
```

Native **Terraform** takes the equivalent `arc_sql_host = { resource_group_name = "rg-sql-pilot", machine_name = "SQLPILOT" }`. To manage the extension, add `extension = { license_type = "LicenseOnly", excluded_instances = ["OTHER_INSTANCE"] }` with the correct values. Run `terraform init`, review `terraform plan`, then apply. When taking over an existing extension, import its ARM ID into `azurerm_arc_machine_extension.sql[0]` after matching its current settings. When moving an already-managed extension back to outside management, transfer its state ownership before removing the nested configuration. Otherwise Terraform will propose uninstalling it. The original starter's retired `arc-sql-deployment` object contained only empty deployment metadata. Existing users can preserve its deployment history by removing only the old `azurerm_resource_group_template_deployment.arc_sql` binding from Terraform state after checking the deployed template.

Both formats create a custom **subscription-level definition** with a resource-level assignment named `arc-sql-health` on the selected machine. Creating the definition and assignment requires suitable policy permissions in those scopes. The policy checks that this machine's child SQL extension uses the Microsoft publisher, Windows SQL handler and succeeded provisioning state. It audits drift without remediation. The verifier additionally checks the running handler version and its reported status. [Policy audit semantics](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/effect-audit-if-not-exists) · [Extension API](https://learn.microsoft.com/en-us/rest/api/hybridcompute/machine-extensions/get?view=rest-hybridcompute-2025-01-13)

For query auditing, set `queryAuditWorkspaceId` in the Bicep host object, or `query_audit_workspace_id` in Terraform with monitoring enabled, to a separate security workspace resource ID. This exports the starter workspace’s **Audit** category to `LAQueryLogs` for tracking who queried operational data. Restrict access to query text and allow for log ingestion costs. [Log Analytics query auditing](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/query-audit)

## Collect Azure evidence

Use an identity able to read the connected machine, its extensions and Arc SQL instance inventory in the machine's resource group, and query `Microsoft.PolicyInsights/policyStates/queryResults/action` at that scope. Wait for the extension to report inventory and Azure Policy to evaluate the assignment. An authorized platform operator can request a policy scan with `az policy state trigger-scan --resource-group rg-sql-pilot --no-wait`. Reporting and RBAC propagation can take time.

```powershell
python -m pip install requests
$env:ARM_ACCESS_TOKEN = az account get-access-token --resource https://management.azure.com/ --query accessToken -o tsv
python verify.py --machine-id $machineId --witness sql-witness.json --timeout 600
```

The receipt requires the same Arc machine identity, Windows host name, SQL instance, build, edition and fresh inventory. It checks the exact policy assignment and machine for a recent **Compliant** result. The default allowed age for the witness, reported inventory and policy state is 36 hours. Supply `--after <ISO-8601-UTC>` to require both Azure reports after a specific configuration change. A stale, missing or inconsistent result exits unsuccessfully. Refresh the token and rerun when necessary. [Arc SQL inventory](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/data-collection) · [Policy states API](https://learn.microsoft.com/en-us/rest/api/policyinsights/policy-states/list-query-results-for-resource-group?view=rest-policyinsights-2024-10-01)

## Local verification

From the starter directory, run the following commands. The optional Developer-image check runs an isolated SQL Server 2022 Developer container bound to loopback under Microsoft's development/test licensing terms. It queries a real engine using the same encrypted SQL client code. It uses the measured row as input to an Arc and Policy Insights HTTP fixture and removes the container at completion.

```shell
terraform -chdir=terraform init
terraform -chdir=terraform test
python management/test_templates.py --bicep bicep
python management/test_management.py
python management/test_management.py --developer-image mcr.microsoft.com/mssql/server:2022-latest
```

The policy and inventory fixture exercises pagination, incorrect source or instance, SQL version drift, extension errors, noncompliance and stale reporting. The local engine runs on Linux and supplies authentic SQL metadata. A Windows Arc agent, live policy evaluation, Entra permissions, host-specific licensing and actual inventory publication require the operator's approved server and subscription.
