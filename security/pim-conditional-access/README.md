# Privileged access foundations and resource-group tag policy

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

This starter prepares Azure resources for an identity-governance rollout. Both implementations define an Environment-tag policy at subscription scope and assign it **only to the starter resource group**. The Indexed rule denies creation or updates of resources that support tags and location when the Environment tag is absent. PIM eligibility, activation settings and Conditional Access policies are tenant rollout tasks. [Azure Policy modes](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/definition-structure-basics#resource-manager-modes)

| Capability | Terraform | Bicep |
| --- | --- | --- |
| Tag policy | One subscription definition and one resource-group assignment. | Same scopes, implemented through a resource-group module. |
| Entra groups and Azure RBAC | Creates two security groups. The read-only group gets permanent Reader on the starter group. The privileged group starts without an Azure role. | Directory groups and role assignments are managed separately. |
| Monitoring | Enabled by default. Creates a workspace with 30-day default retention, a user-assigned identity and a subscription activity-log diagnostic setting for Administrative, Security, Policy and Alert. Set `enable_monitoring=false` to omit all three. | Creates a workspace with 90-day default retention. The template has no activity-log export or managed identity. |

Use one implementation for a given deployment. The Terraform resource group is `rg-pim-conditional-access-<environment>`. Bicep uses `rg-<projectName>-<environment>-<resourceSuffix>`. The policy checks for the presence of the tag. It does not supply tag values or remediate existing resources.

## Review an earlier deployment

Earlier Bicep versions assigned the Deny policy at **subscription scope**. The same assignment name under a resource group has a different ARM ID. An incremental deployment leaves the old assignment in place. Updating the shared definition to Indexed also changes evaluation for every other assignment that references it. Before rollout, inspect the existing definition, assignments, exclusions and exemptions with the policy owner. Compare these two IDs using your actual subscription, resource group and suffix.

```text
/subscriptions/<sub>/providers/Microsoft.Authorization/policyAssignments/require-env-tag-<suffix>
/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Authorization/policyAssignments/require-env-tag-<suffix>
```

Use `az policy assignment show --name <assignment-name> --scope <subscription-or-rg-id>` to inspect each scope, then preview with `az deployment sub what-if` or `terraform -chdir=terraform plan`. Verify the group assignment and the inherited effective policies on a second group. The owner must separately approve retiring or retaining an older subscription assignment. This starter performs no automatic deletion. For an existing Terraform deployment, review the Indexed definition change and preserve the existing group assignment address, both Entra group object IDs and the read-only group's Reader grant. [Azure Policy assignment scope](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/scope)

## Tenant prerequisites

Provisioning requires access to the chosen subscription, permission to create the group and subscription policy definition, and permission to assign policy at the group. Terraform also needs Microsoft Graph permission to manage its two groups, permission to assign the Azure Reader role at the group, and diagnostic-setting permissions if monitoring is enabled. Restrict access and choose retention for subscription activity data in the destination workspace. [Azure Policy access control](https://learn.microsoft.com/en-us/azure/governance/policy/overview#azure-rbac-permissions-in-azure-policy)

For an optional PIM rollout, license participating users with Microsoft Entra ID P2 or Microsoft Entra ID Governance. An authorized administrator must define the actual eligible Azure role, resource scope, activation duration, approvals and any MFA requirement, then exercise activation and expiry with a test user. Group creation grants no Contributor eligibility. [PIM licensing](https://learn.microsoft.com/en-us/entra/id-governance/licensing-fundamentals#privileged-identity-management)

Conditional Access generally requires Microsoft Entra ID P1 or a license that includes it. Sign-in-risk and user-risk policies require ID Protection in P2. Choose target identities, applications, exclusions and emergency access accounts with the identity owner. Use report-only evaluation and inspect representative sign-ins before enforcing a separately authorized policy. [Conditional Access licensing](https://learn.microsoft.com/en-us/entra/identity/conditional-access/overview#license-requirements)

## Local validation and preview

Run from this directory. The native Terraform suite uses Terraform 1.13.5, AzureRM 3.x, AzureAD 3.10.x and Random 3.x. When upgrading from AzureAD 2.x, retain existing state and inspect both group IDs and the Reader grant in the upgrade plan.

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py
```

The Terraform mocks check the directory groups, Reader and policy assignment scopes and the monitoring switch. The Bicep snapshots evaluate both full ARM resource IDs and the Indexed Deny rule for two input sets. For an approved Azure preview, set the Terraform `project_name` input or use `az deployment sub what-if --location eastus --template-file bicep/main.bicep --parameters projectName=<name>`. Live assignment enforcement, tenant licenses, identity permissions, activity-log delivery and sign-in behavior require the target environment.

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.Authorization/roleEligibilityScheduleRequests.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Authorization/roleEligibilityScheduleRequests. Existing groups, role grants and a tag-policy assignment do not deploy the named PIM or Conditional Access capability.

## Exchange pilot

The [Exchange access pilot](exchange-pilot/README.md) applies scoped Conditional Access rules and provides separate acceptance procedures for Outlook desktop, Outlook mobile and Outlook on the web.

The single-account AWS pilot grants a dedicated SAML role to one Entra user and verifies the assigned session and the excluded-user sign-in decision. [Configure and exercise AWS federation](aws-federation/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
