# Approved application subscription vending

Platform teams use this companion to vend one application landing zone per approved request. The Bicep entry point calls Microsoft’s `avm/ptn/lz/sub-vending:0.8.0`. The Terraform entry point uses AzureRM and AzAPI. Both place the subscription in the selected management group, merge three governance tags, configure a monthly budget with an email alert above 80% of actual spend, and grant an existing Microsoft Entra group Contributor on its new application resource group. The deployment outputs identify the subscription and resource group for handoff. [Architecture Center guidance](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/subscription-vending) · [Azure Verified Module](https://github.com/Azure/bicep-registry-modules/tree/avm/ptn/lz/sub-vending/0.8.0/avm/ptn/lz/sub-vending)

| Request mode | Billing and subscription behavior |
| --- | --- |
| `create` | Creates a billable Azure subscription alias at one approved Enterprise Agreement enrollment account. The alias is stable across retries. |
| `adopt` | Uses a known same-tenant subscription GUID, moves it to the approved management group and configures it. It creates zero billing aliases. Review inherited policies and permissions before moving a running workload. |

## Platform setup

1. Configure a private platform repository and protect `main`. Require platform review on `approved/`, `platform-policy.json`, deployment code and workflow changes. The policy file contains sample names. Replace them with the exact destination management groups and permitted EA billing scopes. Budget amounts use the billing account’s currency. Select a valid budget start date on the first day of a month.
2. Give the platform deployment identity the required rights for its selected mode. For creation it needs EA subscription-creation rights at the enrollment account. Placement requires rights at the subscription and applicable source and destination management groups. Provisioning requires deployment operations at the target scopes, subscription tags and budgets, resource group creation, and authorization to assign Contributor to the designated group. The workload group receives access only to its application resource group. The group and targets must already exist. [Create EA subscriptions](https://learn.microsoft.com/en-us/azure/cost-management-billing/manage/programmatically-create-subscription-enterprise-agreement) · [Move subscriptions between groups](https://learn.microsoft.com/en-us/azure/governance/management-groups/manage)
3. Record business approval in your ITSM or review system. Add one file named `approved/<requestId>.json` based on the appropriate fixture. Supply the approval reference, application group object ID, cost center, budget contact, placement and mode-specific fields. The tool treats the protected catalog as its approval source. A status string in an unreviewed submission does not provide authorization.
4. The validator checks every request before rendering one. It rejects colliding aliases or adopted subscription IDs, ambiguous JSON, unavailable destinations, mixed creation and adoption inputs, and missing approvals. The Git comparison also blocks removal and changes to existing mode, alias, subscription or billing binding, application group and region. Retain each fulfilled request and manage changes to identity or ownership through an explicit platform migration. Validate the actual EA enrollment, subscription ownership, group membership, pre-existing aliases and resource names in your tenant before the first deployment.

## Bicep deployment workflow

Copy `subscription-vending.yml` to `.github/workflows/` in the platform repository, keeping this starter at its original path. Configure a GitHub environment named `subscription-vending` for the protected `main` branch and set `AZURE_CLIENT_ID` and `AZURE_TENANT_ID`. The Azure deployment identity needs a GitHub federated credential whose subject is `repo:OWNER/REPO:environment:subscription-vending`. The included workflow leaves the approved directory empty until you add a real request.

A pull request validates the entire catalog against the base commit without Azure sign-in. A merge affecting requests starts one Bicep deployment per changed request, using the current protected catalog. Each deployment reports both handoff outputs. Retry a failed deployment under the same request ID and alias after access or billing propagation completes. An accepted alias can exist before the budget or handoff succeeds. The budget sends an alert and permits spending to continue. [Azure budget guidance](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)

## Terraform deployment

As an alternative, render the same request for Terraform. Add your platform’s backend configuration to the Terraform root and initialize locked remote state dedicated to the request, with a consistent key such as `subscriptions/app-prod.tfstate`. Supply the platform provider context, including `ARM_SUBSCRIPTION_ID`, and review the saved plan. Choose one IaC implementation as the owner of a given request.

```sh
python request.py --catalog approved --policy platform-policy.json --request app-prod --format terraform > /tmp/app-prod.tfvars.json
terraform -chdir=terraform plan -var-file=/tmp/app-prod.tfvars.json -out=/tmp/app-prod.tfplan
```

Apply the reviewed plan as your authorized deployment step. Terraform protects its created subscription resource with `prevent_destroy`. Retain the request and its state throughout the subscription lifecycle. The application's RG role permits workload deployment there. Network peering, directory group creation, Defender configuration and tenant billing agreement types other than EA are extensions to this starter.

## Local tests

The fixtures under `fixtures/approved/` contain synthetic subscription and principal IDs. The local tests need Python, Git, Terraform 1.13 or later, and a Bicep CLI with `snapshot` support. Initialize providers and restore the published AVM once. Subsequent checks reuse the local caches and require no Azure account.

```sh
terraform -chdir=terraform init -backend=false
bicep restore bicep/main.bicep
python -m unittest discover -s tests -p test_requests.py -v
python tests/test_iac.py
```

The tests verify immutable bindings, conflicts, approved inputs and equivalent rendered parameters. They evaluate both the create and adopt paths through native mock Terraform plans and the published AVM’s Bicep deployment snapshots. Azure billing acceptance, eventual consistency, inherited policy effects and live role propagation require a tenant run.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
