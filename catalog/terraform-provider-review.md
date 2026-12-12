# Terraform provider compatibility review

Across the 337 current native configurations, 333 validate with the four candidate providers and 331 pass mock suites totaling 953 cases. The four retired or historical resource schemas require their selected providers. The Grafana Essential suite also requires its historical provider. All 337 validate on their selected versions. [Current per-root results](terraform-provider-compatibility.json) · [Native validation and test scope](terraform-audit.json)

## December 11 remaining native migrations

At `712f6195`, Terraform 1.13.5 ran the four candidate providers across all 283 native configurations. **279 validated and 277 passed their complete mock suites**, with 685 passing cases. The template validated and has no suite. Sixteen previous validation failures now pass, along with the five AKS suites that previously stopped before the registry assignment. [Results at that revision](https://github.com/cterpening/AzureArchitecture/blob/a0bd1cc8c644eb3c2fc38db3aa0ff03df5a02031/catalog/terraform-provider-compatibility.json)

| Change | Verification and adoption |
| --- | --- |
| Defender for Cloud | Both subscription contacts keep the old default name `default1`, the recipient and existing notification flags. A synthetic 3.x contact kept its ARM ID on 5.16.0. Giving it another name requested replacement. Match the actual contact name and recipients in a refreshed plan. [Defender contact](../security/defender-for-cloud/README.md) · [Contact with phone](../security/microsoft-defender-for-cloud/README.md) |
| Recovery Services | Seven starters retain nine vault declarations. AzureRM 5 removed the old soft-delete switch. An AzAPI read checks the effective vault policy before downstream protection setup. It accepts `Enabled` and `AlwaysON`. Fourteen mock plans and 28 mocked-state cases exercised the checks at their intended vault IDs. Existing installations need read access to the vault backup configuration. [Vault adoption and permissions](../devops/backup-recovery-vault/README.md) |
| Portal dashboard and SAP | The dashboard uses the supported resource type. Adopt the existing ARM ID before upgrading. SAP retains OS disk deletion, its force-delete setting, both floating IPs and the HANA disk LUNs. The previous provider had already stopped using its graceful-shutdown switch. The old and new SAP plans contained the same 67 HA or 41 single-instance resource addresses. [Dashboard import](../devops/azure-dashboard/README.md#adopt-an-existing-dashboard) · [SAP on Azure](../industry/sap-on-azure/README.md) |
| Private data and backup | Moodle reads its NFS mount IP from the volume's mount target. Redis/Cosmos keeps key authentication disabled and both private DNS links attached to the correct zones. The blob backup policy retains 30 days of operational retention. Review the mount, authentication, links and retention against existing state. [Moodle](../web/moodle-netapp-files/README.md) · [Redis/Cosmos](../database/event-driven-redis-cosmos/README.md) · [Blob backup](../disaster-recovery/backup-vault/README.md) |
| Networking | The optional legacy NSG flow log retains its NSG ID, storage, version and Traffic Analytics settings. The subnet module preserves each tier's service endpoints and opt-out. Review existing flow logs and endpoint access on the actual network. [NAT egress](../networking/nat-gateway-secure-egress/README.md) · [Network security module](../networking/network-security-module/README.md) |
| AKS registry access | Five full-graph test suites supply the missing Azure-generated kubelet identity in a disposable checkout. The production configurations still read the cluster's actual kubelet identity. All ten default and monitoring-off plans verified the principal, `AcrPull` role and registry scope. [Audit fixture](../scripts/README.md) |

Four native configurations retain providers that expose their workload resource types. HPC Cache and Azure Orbital stay on 4.x. MariaDB and Lab Services stay on 3.x. Grafana + Prometheus validates on 5.16.0, but its Essential test requires the existing 4.76.0 pin. [Historical workload pins](#earlier-five-azurerm-migrations) · [Grafana tiers](../devops/grafana-prometheus/README.md)

## December 11 activity log alert migrations

Five native Terraform activity log alerts now set `location = "global"` explicitly on AzureRM 5.16.0. AzureRM 3.117.1 supplied this location by default. The six mock plans passed at `0985a16f` with Terraform 1.11.0 and 1.13.5. Version 1.11.0 is the minimum for these starters because initialization parses their plan-time mock overrides. [Former provider default](https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/internal/services/monitor/monitor_activity_log_alert_resource.go#L63-L72) · [Terraform 1.11.0 release notes](https://github.com/hashicorp/terraform/releases/tag/v1.11.0)

| Starter | What the mock plans verified |
| --- | --- |
| [Monitor Alerts and Action Groups](../devops/monitor-alerts-action-groups/README.md) | The global alert matches the resource-group delete operation in its own resource group and routes to the operations action group. The CPU and query alerts keep their regional settings. |
| [Service Health Alerts](../devops/service-health-alerts/README.md) | Three subscription-scoped rules route incidents, planned maintenance and advisories to one email action group. The advisory rule includes both `Informational` and `ActionRequired`. Changing the monitored services or regions keeps the rule locations global. |
| [Azure Advisor](../governance/azure-advisor/README.md) | The alert matches all `Recommendation` events in its resource group and routes them to the configured recipient. The workspace remains regional. |

A provider plan with synthetic AzureRM 3.117.1 Advisor state preserved the alert ID, location, scope, criteria and action group on 5.16.0. Changing only the location to `westeurope` requested replacement. For each deployed alert, review a refreshed plan against its actual location, scope, criteria and action-group ID. Confirm delivery to the intended recipient in the target subscription. [AzureRM activity log alert schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/monitor_activity_log_alert.html.markdown)

At `0985a16f`, **263 of 283 native roots validated** and **256 complete mock suites passed** (634 cases). The three migrated roots were rerun. The other 280 results were retained after verifying their input fingerprints, checker and provider versions. [Results for that revision](https://github.com/cterpening/AzureArchitecture/blob/dabdd510c736c48e046c758e4fbae238ab74c7a9/catalog/terraform-provider-compatibility.json)

## December 11 federated credential migrations

The native Management Groups and Managed Identity Federation starters now pin AzureRM 5.16.0. Each credential uses the ARM ID of the same user-assigned identity. Seven mock plans passed at `7ca2adce`. They cover the optional GitHub reporting credential, its Workloads Reader assignment, and the AKS credential with default and alternate issuer and service account settings. The AKS identity retains Storage Blob Data Reader at subscription scope. [Management Groups](../governance/management-groups/README.md) · [Managed Identity Federation](../security/managed-identity-federation/README.md)

**Upgrading existing state.** Keep the normal refresh enabled when saving the first plan. With synthetic AzureRM 3.117.1 state for each credential, 5.16.0 dropped the old `parent_id` during state decoding. Planning without a refresh then proposed replacement. The 5.16.0 resource read reconstructs `user_assigned_identity_id` from the credential's ARM ID. Synthetic state containing both parent fields as written by a 4.81.0 refresh retained the original parent and planned no replacement. Changing the parent produced a replacement in both test cases. Before applying, confirm that the refreshed plan preserves the credential ID, parent identity, issuer, subject, audience and role assignment. [AzureRM 5.16 resource read](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/managedidentity/resources/federated_identity_credential/r_flatten.go) · [AzureRM 4.81 resource read](https://github.com/hashicorp/terraform-provider-azurerm/blob/v4.81.0/internal/services/managedidentity/federated_identity_credential_resource.go)

At `7ca2adce`, the four-provider comparison recorded **260 of 283 roots validated** and **253 complete mock suites passed** (628 cases). The two changed roots were rerun. The other 281 retained their previous results after their input fingerprints, provider candidates and checker were verified. [Per-root results for the credential migration](https://github.com/cterpening/AzureArchitecture/blob/76177aee237f47fc2db29258a58e496191a3848b/catalog/terraform-provider-compatibility.json)

## December 11 Synapse Link and Event Grid migrations

The two Cosmos DB Synapse Link starters and two Event Grid starters now pin AzureRM 5.16.0. Terraform 1.13.5 validated all four and passed nine mock plans. The four native Bicep entry points also compiled with Bicep 0.49.2.

| Resource | Behavior to confirm in an existing-state plan |
| --- | --- |
| Cosmos DB SQL containers | `telemetry` retains one Hash key at `/deviceId` and 400 RU/s. `container-items` retains its single `/id` Hash key and its existing throughput policy. Both retain unlimited analytical storage TTL and leave the partition key version unspecified. Check for any proposed container replacement. [Telemetry](../data/cosmos-db-synapse-link/README.md) · [Synapse Link](../data/synapse-link-cosmos/README.md) |
| Event Grid subscriptions | The topic delivery path keeps the existing `events` destination and blob dead letters. The domain delivery path keeps the `inventory-updates` queue and its two inventory event types. Both keep 30 delivery attempts over 1,440 minutes. Check the destination IDs, identity selection and archive setting when upgrading deployed subscriptions. [Topic delivery](../integration/event-driven-architecture/README.md) · [Queue delivery](../integration/event-grid-driven/README.md) |

At `51bc5f23`, the full comparison against AzureRM 5.16.0, AzAPI 2.14.0, AzureAD 3.10.0 and Random 3.9.1 validated **258 of 283** roots. **251 passed complete mock suites** (621 cases). All four migrated roots moved from candidate validation failures to passing suites. Of the remainder, 25 failed candidate validation, five AKS mocks still lack a generated kubelet identity, and the Grafana Essential case uses its own 4.x provider. The template validated and has no suite. [Results of the full sweep](https://github.com/cterpening/AzureArchitecture/blob/e7f74853c8b28ca68f6a9c13ecb1f94532a585fd/catalog/terraform-provider-compatibility.json)

## December 11 native provider migrations

At `e885d482`, Terraform 1.13.5 passed formatting, backend-disabled initialization and validation for 22 distinct native roots. The 88 passing mock plans include the separate create/adopt fixtures for subscription vending and both registry authorization cases for cross-region AKS. Two Redis starters appear in both the DNS and AzAPI groups below.

| Migration | Local result and adoption check |
| --- | --- |
| Private DNS | Seven AzureRM 5.16.0 roots use the zone's ARM ID for private records or VNet links. The 20 mock plans include multi-zone linking, the public/private resolver split, Redis, SQL and WordPress. Compare the deployed zone, link and record IDs in an existing-state plan. |
| Retail Personalization | AzureRM 5.16.0 declares one unit of the regional Standard deployment SKU. Both mock plans retained the model deployment and the Cosmos container's partition key and throughput. |
| Managed Grafana | Two Standard starters use AzureRM 5.16.0 and accept majors 12 and 13. Grafana + Prometheus pins 4.76.0 to retain the Essential option for existing workspaces on major 12. Six mock plans passed across the three roots. Verify the target workspace's tier, major, dashboards and plugins before adoption. The Grafana + Prometheus Bicep and AVM Terraform variants also request major 12. The Bicep output reads the PromQL query endpoint from the workspace. Both Bicep tier snapshots and all three AVM mock plans passed. [Grafana + Prometheus adoption](../devops/grafana-prometheus/README.md#terraform) |
| AzAPI | Thirteen native roots use 2.14.0. Twelve use typed request bodies and the cross-region AKS root reads object outputs directly. The 66 mock cases include subscription adoption and both AKS registry permission modes. For runners that relied on the 1.x managed-identity default, set `ARM_USE_MSI=true` and verify the intended identity. [AzAPI 2 upgrade guide](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/docs/guides/2.0-upgrade-guide.md#breaking-changes) |

At `e885d482`, with AzureRM 5.16.0, AzAPI 2.14.0, AzureAD 3.10.0 and Random 3.9.1 forced together, **254 of 283 roots validated** and **247 passed their full mock suites** (609 cases). The previous sweep recorded 236 and 228 respectively. Six roots validated but errored during a mock plan. Five AKS mocks lack a service-created kubelet identity, and the Grafana + Prometheus Essential case requires its selected 4.x provider. The template validated and has no suite. [Comparison at that revision](https://github.com/cterpening/AzureArchitecture/blob/164f20c37c966ce7a41a583ece9b6560b847dea4/catalog/terraform-provider-compatibility.json)

At this revision, the 29 candidate validation failures included the four Synapse Link and Event Grid configurations migrated above. Seven other roots explicitly configured Recovery Services soft delete. Check the deployed vault protection policy before changing those roots.

## Earlier five AzureRM migrations

The five migration families affected **196 original Terraform roots**. Of these, 190 now pin AzureRM 5.16.0. Four use a 4.x release that supports the new configuration syntax and their existing workload. Two retain AzureRM 3.x. Each exception below has local validation and mock-plan evidence. [Tests with each starter’s own providers](terraform-audit.json)

| Native starter | Tested AzureRM | Reason for retaining this release |
| --- | --- | --- |
| [HPC Cache](../compute/azure-hpc-cache/README.md) | 4.58.0 | AzureRM 5 removed the HPC Cache workload resource. |
| [Azure Orbital](../industry/azure-orbital/README.md) | 4.81.0 | AzureRM 5 removed the spacecraft and contact-profile resources. |
| [Backup and disaster recovery](../devops/backup-disaster-recovery/README.md) | 4.81.0 | The starter explicitly controls Recovery Services vault soft delete. The 5.x resource removes that argument. |
| [SAP on Azure](../industry/sap-on-azure/README.md) | 4.81.0 | The VM lifecycle configuration explicitly disables graceful shutdown. AzureRM 5 removes that control. |
| [MariaDB](../database/mariadb/README.md) | 3.117.1 | Later releases remove the MariaDB server and database resources. Its tests exercise the 3.x diagnostic block. |
| [Lab Services](../devops/lab-services/README.md) | 3.117.1 | Later releases remove the lab plan and lab resources. The 3.x tests exercise operator-selected metrics and monitoring opt-out. |

The configuration comparison checked the scope, destination and category selections of the diagnostic settings, including eight dynamic metric blocks. All 59 reviewed vaults keep their authorization mode (46 RBAC, 13 access policy). The upgraded AKS clusters use manual node provisioning and preserve their issuer settings. Mock tests also check parent ARM IDs, private checkpoints, listener permissions and public media access. Existing infrastructure needs a state-backed plan before adoption.

Using each affected starter’s own providers, all **196** passed formatting, backend-disabled initialization and validation. **453 mock-plan cases passed** across those roots. Of the 196, 189 passed full-graph suites, two use targeted suites by design, and five AKS roots passed targeted replays because the mock omits the kubelet identity that Azure creates. The diagnostic discovery harness separately passed 12 cases across five starters. [Repository audit and reproduction commands](repository-audit.md)

At `bc6e5920`, **236 of 283 roots validated** with all four candidate releases together, up from 55. **228 passed their mock suites** (518 cases), seven validated but failed their mock suite, and the template passed validation. The other 47 failed candidate validation. A repeat at `985e0cafdc`, after moving native configurations to `terraform/`, reproduced all 283 per-root outcomes and mock case counts. [Historical comparison](https://github.com/cterpening/AzureArchitecture/blob/f43a7f7c485a787272acb1e12e2494f3dc5979c4/catalog/terraform-provider-compatibility.json)

## Upgrading an existing installation

Check the AzureRM version in the starter’s `terraform/` folder. The AVM subdirectory is a separate configuration with its own module and provider requirements. For an existing installation, save a recoverable state snapshot and the current dependency lock file. Follow the upgrade guides for each major version crossed. Set `ARM_SUBSCRIPTION_ID` to the intended subscription for a live plan and check registration of the resource providers used by the workload. AzureRM 5 defaults to registering none. [AzureRM 4 upgrade guide](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/guides/4.0-upgrade-guide.html.markdown) · [AzureRM 5 upgrade guide](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/guides/5.0-upgrade-guide.html.markdown)

| Migration | What to check in the plan |
| --- | --- |
| Diagnostic settings | Compare the target, destination and selected categories. Each enabled category gets an `enabled_metric` block. An empty selection should continue to omit metrics. Check enabled and monitoring-disabled cases. |
| Key Vault | Match `rbac_authorization_enabled` to the deployed vault. Vaults using access policies need `false`. For RBAC vaults, verify the existing principals, role assignments and scopes before applying. |
| Storage | Check each child’s parent ARM ID and any dependent role scope, URL or output. The migrated accounts explicitly preserve their earlier allowance for public containers where the old provider supplied it by default. Each container still has its own access level. Inventory any externally managed containers before tightening the account setting. For a static website split into a separate resource, import the settings using the storage account’s ARM ID. |
| Event Hubs | Check the namespace ID, hub name, partitions, retention, consumer groups and authorization rules. Moving a hub to a different namespace changes its identity. |
| AKS | Check the node provisioning mode, system pool, autoscaling limits and OIDC issuer. The starters with operator-managed pools use `Manual`. Match the issuer setting to the deployed cluster before upgrading. Review any proposed pool rotation or cluster replacement. |

In a disposable checkout, run `terraform init -backend=false` and `terraform validate` from the starter’s `terraform/` folder. Run `terraform test` where a starter includes a suite. Use the repository audit for the shared monitoring tests in other roots. For a deployed installation, initialize against its existing backend, run `terraform init -upgrade` with the intended provider constraints, review the lock-file changes, and inspect a saved plan before applying. The local mock suites exercise configuration and provider schemas. State upgrades, effective Azure permissions and workload traffic need the target environment.

## Earlier integrated comparison on December 9, 2026

At commit `c2c386e90ec8b4b3c9c63f207fa1b3d9048f80a7`, **55 of 283 roots passed candidate validation, 48 passed their mock suites, and 228 failed validation.** Six passed validation and failed during a mock plan. The template passed validation and has no suite. The 48 successful suites ran 122 cases. [Archived results for that revision](https://github.com/cterpening/AzureArchitecture/blob/8f9f455e9cb7f5f558f04853d74661b5d4bb41b3/catalog/terraform-provider-compatibility.json)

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
$review.roots | Where-Object root -eq 'data/databricks-modern-analytics/terraform' | ConvertTo-Json -Depth 8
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
| AzAPI | 15 | [2.14.0](https://github.com/Azure/terraform-provider-azapi/releases/tag/v2.14.0) | `1934365aac45ce429b9fd388e420a668516a199218c55266385c50b0bccd346d` |
| AzureAD | 1 | [3.10.0](https://github.com/hashicorp/terraform-provider-azuread/releases/tag/v3.10.0) | `9087fe2842d4c9cbb10e58a679cf2ed1fe04528411cb460e6c44112205719a70` |
| Random | 109 | [3.9.1](https://github.com/hashicorp/terraform-provider-random/releases/tag/v3.9.1) | `8c2b8c6a7ccdec16b73e2fb9f3700ea097f58c592571e4c5de60c93d2301732c` |

## Blockers identified in the initial comparison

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

## Earlier isolated AzAPI and AzureAD comparison

A second run kept AzureRM at the checked 3.117.1 or 4.58.0 version and Random at 3.9.1. It tested the 15 roots that use or declare AzAPI or AzureAD.

- Of 14 AzAPI roots, seven failed validation and another three failed their mock plans. Nine failures involved string request bodies. The AKS cross-region starter also supplied the removed `enable_hcl_output_for_data_source` argument. AzAPI 2 expects native HCL objects for request bodies and returns objects for outputs. [AzAPI 2 upgrade guide](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/docs/guides/2.0-upgrade-guide.md)
- The three Redis database starters passed their isolated mock plans but at that revision called `jsonencode` on request bodies containing computed principal IDs. Their mocks cannot prove those computed payloads can be sent successfully. The fourth passing root, `industry/azure-arc`, declared AzAPI without using an AzAPI resource.
- AzureAD 3.10.0 passed both mock plans for the two group resources in `security/pim-conditional-access`. Updating a deployed directory requires checking tenant permissions and existing state. [AzureAD 3 upgrade guide](https://github.com/hashicorp/terraform-provider-azuread/blob/v3.10.0/docs/guides/3.0-upgrade-guide.md)

## Reproduce the comparison

Run these commands from the repository root with Git, Python 3.11+ and Terraform 1.13.5 available. The checker writes one JSON record per root, including the installed versions, source filename, line, diagnostic detail and mock summary.

```powershell
python -m pip install "python-hcl2>=7,<8"
python scripts/compare-provider-versions.py --native-only --output provider-candidate.json
```

Use `--root governance/resource-graph/terraform` to repeat one root, or `--plugin-dir <mirror>` for a filesystem mirror. For a supporting-provider comparison, include the four candidate versions plus the starter versions of AzureRM (3.117.1, 4.58.0 and 4.81.0) in the mirror, then run the command below. The checker selects roots that declare or use the requested providers.

```powershell
python scripts/compare-provider-versions.py --native-only --plugin-dir <mirror> --candidate azure/azapi=2.14.0 --candidate hashicorp/azuread=3.10.0 --output supporting-providers.json
```

The checker reuses the tracked-root inventory and credential-free mock-suite rules from the baseline audit. It selects native providers once per distinct requirement set and places an exact Terraform provider override in a private copy of each root. The output keeps upgrade diagnostics separate from the baseline. [Terraform override semantics](https://developer.hashicorp.com/terraform/language/files/override) · [Baseline audit](terraform-audit.json)
