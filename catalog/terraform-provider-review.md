# Terraform provider compatibility review

## Integrated comparison on December 9, 2026

At commit `c2c386e90ec8b4b3c9c63f207fa1b3d9048f80a7`, **55 of 283 roots passed candidate validation, 48 passed their mock suites, and 228 failed validation.** Six passed validation and failed during a mock plan. The template passed validation and has no suite. The 48 successful suites ran 122 cases. [Per-root results and verification history](terraform-provider-compatibility.json)

The full sweep at `c803dc3b44632c60a7b1b8cc64f055bc3db82f32` validated 54 roots and passed 47 suites. The follow-up fingerprinted all 283 roots in both checkouts, including tracked sibling inputs. The checker and candidate versions matched. It retained the results for 281 roots with identical inputs and ran the two changed roots again. The Entra PIM resource-group policy passed both cases. The basic web application passed all three cases after its SQL diagnostic setting switched to `enabled_metric`.

| AzureRM selected by the starter's own constraints | Roots | Candidate validation passed | Candidate validation failed |
| --- | ---: | ---: | ---: |
| 3.117.1 | 251 | 37 | 214 |
| 4.58.0 | 30 | 16 | 14 |
| 5.16.0 | 2 | 2 | 0 |

Data Factory ETL passes both Spark/monitoring cases after its diagnostic setting moved to `enabled_metric`. The legacy `metric` block still appears in native errors for 150 roots. Azure Sandbox and Resource Graph use AzureRM 5.16.0 in their own configurations. The Entra PIM starter uses AzureAD 3.10.0. All three also passed with the full candidate set. The integrated sweep included the Databricks sibling notebook, registration manifest and publisher script. Databricks Modern Analytics still reported the removed diagnostic `metric` block and the required Key Vault authorization setting.

The JSON contains a row for each starter, companion and template, with the exact provider versions, native diagnostics, repository-relative filenames within the root and mock case counts where tests ran. For example, this PowerShell command retrieves a single starter's result.

```powershell
$review = Get-Content -Raw catalog/terraform-provider-compatibility.json | ConvertFrom-Json
$review.roots | Where-Object root -eq 'data/databricks-modern-analytics' | ConvertTo-Json -Depth 8
```

The pinned-provider audit and the candidate audit ran in different Windows checkouts. Across 2,350 distinct tracked input files, 57 files in 16 roots had different line endings. Recomputing fingerprints after normalizing CRLF to LF matched for all 283 roots. Both reports retain the hashes of the bytes each run actually tested.

## Initial comparison at `6cb40fec`

On December 9, 2026, **53 of 283 tracked Terraform roots passed validation** with the current provider releases. **46 roots also passed their mock suites**, six validated but failed during a mock plan, and the starter template has no plan suite. The other 230 roots failed native provider validation. These counts describe commit `6cb40fec`, before subsequent starter migrations.

| AzureRM constraint at review | Roots | Candidate validation passed | Candidate validation failed |
| --- | ---: | ---: | ---: |
| Baseline resolves to 3.117.1 | 252 | 38 | 214 |
| Baseline resolves to 4.58.0 | 31 | 15 | 16 |
| Total, including the template and companion roots | 283 | 53 | 230 |

The 46 successful suites ran 117 mocked plan cases. Eighteen roots supplied their own tests. Twenty-eight used the repository's default and monitoring-disabled workspace checks. None of the 46 used a targeted plan. The six other suites encountered six errors and skipped five later cases. Local testing covered provider schemas and mocked desired configuration. Live Azure API behavior, existing state upgrades and replacement decisions require a plan against the actual installation.

## Providers tested

The Terraform Registry served the releases below. Each native Windows AMD64 archive matched both its registry digest and its publisher's SHA-256 checksum file. The comparison used Terraform CLI 1.13.5, the same CLI as the repository baseline.

| Provider | Roots using or declaring it | Candidate | Windows AMD64 archive SHA-256 |
| --- | ---: | --- | --- |
| AzureRM | 283 | [5.16.0](https://github.com/hashicorp/terraform-provider-azurerm/releases/tag/v5.16.0) | `00ce79448baa899f9468bbf1dbf213457f58343337a81e94d5050740ba479aa1` |
| AzAPI | 14 | [2.14.0](https://github.com/Azure/terraform-provider-azapi/releases/tag/v2.14.0) | `1934365aac45ce429b9fd388e420a668516a199218c55266385c50b0bccd346d` |
| AzureAD | 1 | [3.10.0](https://github.com/hashicorp/terraform-provider-azuread/releases/tag/v3.10.0) | `9087fe2842d4c9cbb10e58a679cf2ed1fe04528411cb460e6c44112205719a70` |
| Random | 109 | [3.9.1](https://github.com/hashicorp/terraform-provider-random/releases/tag/v3.9.1) | `8c2b8c6a7ccdec16b73e2fb9f3700ea097f58c592571e4c5de60c93d2301732c` |

## First migration blockers

Counts are distinct roots emitting each diagnostic. A root can have several blockers, and fixing one can expose another.

| Roots | Native diagnostic and first change to evaluate |
| ---: | --- |
| 152 | AzureRM rejects the diagnostic setting `metric` block. Emit `enabled_metric` for each enabled category and update assertions that read `.metric`. Eighty-one roots reported this as their only validation error. |
| 55 | Key Vault requires `rbac_authorization_enabled`. Preserve each vault's authorization model when setting it. Forty-four roots also explicitly use the removed `enable_rbac_authorization` name. |
| 42 | Storage child resources require `storage_account_id` and reject `storage_account_name`. Pass the actual parent ARM ID and review callers that use a child resource's ID. |
| 16 | Event Hubs child resources require `namespace_id`. Check each resource's parent reference and remove obsolete name/group arguments. |
| 14 | AKS requires an explicit `node_provisioning_profile`. Match the cluster's provisioning mode and review autoscaling, identity and OIDC settings when crossing the major versions. |
| 12 | Private DNS links or records require `private_dns_zone_id`. Reference the actual zone ID. |
| 11 | Cognitive deployments require the `sku` block and reject the former `scale` block. Preserve each deployment's capacity and deployment type. |
| 3 | Managed Grafana requires a supported explicit major. Two starters request Grafana 10, which 5.16.0 rejects in favor of 12 or 13. Check dashboard and plug-in compatibility before changing the major. |

HashiCorp documents the schema transitions in the [AzureRM 4 upgrade guide](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/guides/4.0-upgrade-guide.html.markdown) and the [AzureRM 5 upgrade guide](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/guides/5.0-upgrade-guide.html.markdown).

In a disposable copy of `data/stream-analytics`, replacing its single enabled `AllMetrics` block with `enabled_metric { category = "AllMetrics" }` cleared the validation error. Both monitoring cases then passed with the candidate versions.

The six roots that first failed at mock-plan time exposed three distinct issues. Azure Video Indexer, Chaos Studio, Azure Sentinel and Static Web Apps API tests read the removed diagnostic metric attribute. Functions Flex Consumption reads the removed container `resource_manager_id` for its role assignment. The subscription-vending Terraform companion supplied AzAPI with a JSON-encoded string.

## Isolated AzAPI and AzureAD comparison

A second run kept AzureRM at the checked 3.117.1 or 4.58.0 version and Random at 3.9.1. It tested the 15 roots that use or declare AzAPI or AzureAD.

- Of 14 AzAPI roots, seven failed validation and another three failed their mock plans. Nine failures involved string request bodies. The AKS cross-region starter also supplied the removed `enable_hcl_output_for_data_source` argument. AzAPI 2 expects native HCL objects for request bodies and returns objects for outputs. [AzAPI 2 upgrade guide](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/docs/guides/2.0-upgrade-guide.md)
- The three Redis database starters passed their isolated mock plans but still call `jsonencode` on request bodies containing computed principal IDs. Their mocks cannot prove those computed payloads can be sent successfully. The fourth passing root, `industry/azure-arc`, declares AzAPI without using an AzAPI resource.
- AzureAD 3.10.0 passed both mock plans for the two group resources in `security/pim-conditional-access`. Updating a deployed directory requires checking tenant permissions and existing state. [AzureAD 3 upgrade guide](https://github.com/hashicorp/terraform-provider-azuread/blob/v3.10.0/docs/guides/3.0-upgrade-guide.md)

## Reproduce the comparison

Run these commands from the repository root with Git, Python 3.11+ and Terraform 1.13.5 available. The checker writes one JSON record per root, including the installed versions, source filename, line, diagnostic detail and mock summary.

```powershell
python -m pip install "python-hcl2>=7,<8"
python scripts/compare-provider-versions.py --output provider-candidate.json
```

Use `--root governance/resource-graph` to repeat one root, or `--plugin-dir <mirror>` for a filesystem mirror. To reproduce the supporting-provider comparison, provide a mirror containing the four candidate versions and baseline AzureRM 3.117.1 and 4.58.0, then run the command below. The checker selects roots that declare or use the requested providers.

```powershell
python scripts/compare-provider-versions.py --plugin-dir <mirror> --candidate azure/azapi=2.14.0 --candidate hashicorp/azuread=3.10.0 --output supporting-providers.json
```

The checker reuses the tracked-root inventory and credential-free mock-suite rules from the baseline audit. It selects native providers once per distinct requirement set and places an exact Terraform provider override in a private copy of each root. The output keeps upgrade diagnostics separate from the baseline. [Terraform override semantics](https://developer.hashicorp.com/terraform/language/files/override) · [Baseline audit](terraform-audit.json)
