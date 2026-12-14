# First-layer controls for a Linux VM workload

This companion assigns seven Microsoft cloud security benchmark checks in one workload resource group. The target is a supported Azure Linux VM and its storage account. One instance of each produces eight expected results because both resources need an owner. The parent Defender starter configures subscription-level protection plans. [Architecture Center reference](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-security-build-first-layer-defense)

| Benchmark | Azure Policy observation |
| --- | --- |
| NS-2 | Storage public network access is disabled or secured by a perimeter. |
| IM-1 | The account rejects shared-key authorization. |
| DP-3 | The account requires TLS 1.2. |
| LT-3 | The supported Linux VM has Azure Monitor Agent installed. Check ingestion at the intended workspace separately. |
| BR-1 | The VM has Azure Backup protection. Restore testing requires a pilot recovery point. |
| PV-3 | The VM uses Trusted Launch, Secure Boot and a virtual TPM. |
| AM-1 | Both resources have an Owner tag. Agree on a current owner with the workload team. |

The manifest records each public policy ID, reviewed release and upstream source. Assignments follow that major and minor version while Azure automatically applies patch releases. [Control definitions](controls.json) · [Azure Policy version selection](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/assignment-structure#policy-definition-id-and-version)

## Install and collect evidence

Deploy [Bicep](bicep/main.bicep) to the pilot resource group, or give [Terraform](terraform/main.tf) its full ARM resource group ID. Use a dedicated resource group containing representative Linux VMs and storage accounts. The default observes all seven assignments. After verifying the workload can use a private or secured-perimeter storage path and Entra authorization, setting `enforceStorage=true` in Bicep or `enforce_storage=true` in Terraform denies incompatible storage changes under the network and identity policies.

With the pilot subscription selected, collect the actual inventory and Policy Insights results after an evaluation. Run the following in Bash with Azure CLI and Python.

```bash
group=rg-linux-pilot
group_id=$(az group show --name "$group" --query id -o tsv)
az resource list --resource-group "$group" --query '[].{id:id,type:type}' -o json > inventory.json
az policy state list --resource-group "$group" -o json > states.json
python evidence.py --group "$group_id" --inventory inventory.json --states states.json > report.json
```

The report lists one current observation per expected resource and assignment. It returns status 1 for a failed, missing, exempt, stale, conflicting or unversioned result. The default freshness window is 48 hours. Remediate the named resource, wait for another evaluation and retain both reports. The CLI requires read access to the group and its policy states. Installing the assignments requires separate policy assignment permissions. [Azure CLI policy states](https://learn.microsoft.com/en-us/cli/azure/policy/state#az-policy-state-list)

## Local checks

Run `python tests/test_evidence.py` and `python tests/verify_deployment.py --bicep bicep` from this directory. In `terraform`, run `terraform init -backend=false`, `terraform validate` and `terraform test`. The tests exercise both deployment modes and compare sanitized Policy Insights fixtures before and after a rescan. A connected pilot still needs Azure's own compliance results, workload connectivity, log delivery and a restore.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
