# Azure Sovereign Landing Zone

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #247 — Deploy sovereign landing zone guardrails: resource group, Log Analytics (365-day retention), Premium Key Vault with purge protection, and an Azure Policy assignment restricting allowed regions.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for sovereign workloads |
| `azurerm_log_analytics_workspace` | 365-day audit trail retention |
| `azurerm_key_vault` | Premium KV with purge protection for CMK |
| `azurerm_subscription_policy_assignment` | Allowed locations policy (gov regions only) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | prod |
| Workload | sovereign-lz |
| ManagedBy | Terraform |
| Owner | cloud-governance |
| CostCenter | CC-GOV-001 |
| DataClassification | Confidential |

## Notes

- Default location `usgovvirginia` — targets Azure Government Cloud
- Allowed locations policy restricts all resource deployment to US Gov regions
- Key Vault Premium tier required for HSM-backed keys (CMK)
- `purge_protection_enabled = true` prevents vault deletion for 90 days
- Bicep uses `targetScope = 'subscription'` for resource group creation

## Terraform diagnostics

With monitoring enabled, Terraform sends the landing zone vault's AuditEvent logs and platform metrics to its workspace. The scope of this diagnostic setting is the vault. The root currently contains placeholder tenant and subscription IDs; substitute the intended values before any live deployment. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Changing the target resource ID can replace the managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test` locally. The diagnostic mock plans use Terraform CLI 1.11 or newer for plan-time ID overrides.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-ptn-policyassignment 0.2.2](https://registry.terraform.io/modules/Azure/avm-ptn-policyassignment/azurerm/0.2.2). After initialization, run `python scripts/avm_terraform_plans.py governance/sovereign-landing-zone/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/sovereign-landing-zone/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/operational-insights/workspace 0.3.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/operational-insights/workspace/0.3.4/avm/res/operational-insights/workspace), [avm/res/authorization/policy-assignment/sub-scope 0.1.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/authorization/policy-assignment/sub-scope/0.1.0/avm/res/authorization/policy-assignment/sub-scope). The workspace preserves resource-context access, local authentication, and uncapped ingestion when the original template leaves these settings unspecified.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.45 | $13.83 | $165.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
