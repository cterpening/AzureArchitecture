# Azure Policy Initiatives

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #223 — Custom Azure Policy Initiative (Policy Set) for CAF baseline governance.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_policy_definition` | Custom tag-requirement policy |
| `azurerm_policy_set_definition` | CAF Baseline Initiative |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Optional CAF tag inheritance

Enable this pilot to copy **one missing tag** from an existing resource group to its taggable resources. Set the source tag and value on the group first. For example, a child without `CostCenter` can inherit `CC-42` from its group. A child with its own `CostCenter` value keeps it. The built-in policy uses indexed mode, and an empty source tag supplies no value to inherit. The subscription’s custom CAF initiative remains a separate definition. [Microsoft policy definition](https://github.com/Azure/azure-policy/blob/f00a11fea9d0ed9db48f9eed7d1fa04ff7a9810e/built-in-policies/policyDefinitions/Tags/InheritTag_Add_Modify.json)

| Configuration | Behavior |
| --- | --- |
| Omit the pilot | A fresh deployment creates no pilot assignment or role grant. |
| Supply the resource group and tag | Audit is the default. Azure Policy evaluates compliance using `DoNotEnforce`. The assignment gets a system identity with no pilot role grant. |
| Set mode to `enforce` | Azure Policy fills a missing tag on eligible create or update requests. The assignment identity receives Tag Contributor on the target group. |
| Start a remediation task separately | The operator can backfill existing noncompliant resources after reviewing the results. Deploying this starter does not start a remediation task. |

Use the resource group’s name in the deployment subscription. Add one of the following to the corresponding starter’s parameter file.

```hcl
tag_inheritance = {
  resource_group_name = "rg-app-pilot"
  tag_name            = "CostCenter"
  mode                = "audit"
}
```

```bicep
param tagInheritance = {
  resourceGroupName: 'rg-app-pilot'
  tagName: 'CostCenter'
  mode: 'audit'
}
```

The deployment identity needs policy assignment permission on the group. Enforcement also requires permission to create an RBAC assignment on that group. The pilot grants the assignment identity the built-in Tag Contributor role, ID `4a9ae827-6dc8-4573-8ac7-8239d42aa03f`. The published policy lists Contributor for the portal’s automatic role grant. These templates grant Tag Contributor explicitly for the tag operation. The existing starter also publishes policy definitions at subscription scope, which requires definition write access. [Azure Policy modify effect and role requirements](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/effect-modify#modify-properties) · [Tag Contributor permissions](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/management-and-governance#tag-contributor) · [Policy remediation identities](https://learn.microsoft.com/en-us/azure/governance/policy/how-to/remediate-resources)

After deploying audit mode, check the compliance results. The following Bash commands select the exact assignment and group.

```bash
group=rg-app-pilot
scope=$(az group show --name "$group" --query id -o tsv)
assignment="$scope/providers/Microsoft.Authorization/policyAssignments/caf-inherit-tag"
az policy state trigger-scan --resource-group "$group"
az policy state list --resource-group "$group" \
  --filter "PolicyAssignmentId eq '$assignment' and ComplianceState eq 'NonCompliant'" \
  --query '[].resourceId' -o tsv
```

If the list matches your intended scope, select `enforce` and redeploy. Check one taggable test resource created without the tag and one created with its own value. To backfill the group’s existing noncompliant resources, start and inspect a separate task after the role grant has propagated. Use a fresh task name for a new run. [Azure CLI remediation](https://learn.microsoft.com/en-us/cli/azure/policy/remediation)

```bash
az policy remediation create --resource-group "$group" --name costcenter-pilot-01 \
  --policy-assignment "$assignment" --resource-discovery-mode ExistingNonCompliant
az policy remediation show --resource-group "$group" --name costcenter-pilot-01
```

**Rolling back.** Changing Terraform back to audit removes its role grant and stops write-time inheritance. Removing the input removes the assignment as well. With standard incremental Bicep deployments, omitted resources persist. To return an enforced Bicep pilot to audit, redeploy in audit mode and then remove the pilot’s Tag Contributor grant. To turn it off completely, delete its policy assignment after removing the grant. Use the original group when changing scope. Capture the principal before deleting the assignment.

```bash
principal=$(az policy assignment show --name caf-inherit-tag --scope "$scope" --query identity.principalId -o tsv)
az role assignment delete --assignee "$principal" --scope "$scope" \
  --role 4a9ae827-6dc8-4573-8ac7-8239d42aa03f
# To retire the assignment after withdrawing its role:
az policy assignment delete --name caf-inherit-tag --scope "$scope"
```

Changing the policy leaves tags already written on resources. Review existing remediation tasks separately. The offline checks exercise off, audit and enforce modes and verify the target scope and role grant. To repeat them, run `terraform -chdir=terraform test` after initialization and `python bicep/tests/validate.py` with Terraform 1.17.3 and Bicep 0.49.2. The tests used no tenant credentials. Policy evaluation, effective RBAC and successful writes by a real remediation task still require verification in the target subscription.

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## AVM compatibility

**Bicep.** The default subscription deployment creates one policy definition and one policy-set definition. No matching definition or initiative Bicep AVM is published. The tag pilot uses a separate resource-group assignment.

**Terraform.** The default starter defines subscription policy artifacts. The published assignment pattern requires a policy definition ID and creates a new assignment. The ALZ pattern creates its custom policy artifacts at management-group scope.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
