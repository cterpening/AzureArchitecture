# Price a workload and find missing inputs

Start with the [16 workloads](quote_profiles.py) that only had quantities in the [ranges report](RANGES.md). Choose a case, enter a month of usage, then query the saved USD prices or require a live Azure check. The output gives a known monthly subtotal, itemized calculations and a list of fields to complete. It never changes a published estimate or deploys resources.

Run from the repository root with Python 3.11 or later. The JSON commands use the standard library. Excel forms require openpyxl. Neither workflow needs an Azure sign-in. Keep completed forms and reports with confidential terms outside the checkout. Use a new output filename each time.

## Start with a list of services

Use the [Excel tool](workload_sheets.py) when you know the services but need help identifying the inputs. Each tab represents one of the 16 workload designs, including its other components, region and pricing assumptions. Check the scope before entering usage.

```sh
python -m pip install openpyxl==3.1.5
python scripts/cost-estimates/workload_sheets.py list
python scripts/cost-estimates/workload_sheets.py create --service "Event Hubs + Azure Firewall" --service "IBM MQ" --output ../team.xlsx
```

This creates two forms, **TIC export** and **IBM MQ**. Event Hubs alone matches two designs. Join services in the same workload with `+` to narrow the choice, or use a workload name directly. Repeat `--service` for separate forms. Unclear names produce feedback before a file is created. Duplicates produce one form.

You can replace the `--service` arguments with `--services-file ../services.txt` for one selection per line in a UTF-8 text file, or `--all` for all 16. Add `--basis incremental` or `--basis standalone` only if that choice applies to every form.

1. On **Workloads**, use the yellow **Cost basis** dropdown. Choose **Standalone** for new capacity or **Incremental** for the extra cost of using existing services. Leave unused forms and their cost basis blank.
2. Click a workload name. In the yellow **Your entry** column, type values in the stated units. Leave unknowns blank. Use 0 only for a confirmed zero. For a monthly allocation, enter 1 and put the full dollar amount in the price row, or enter 0 if covered. Give a source in either case.
3. Check **Input check**, save the workbook and run the estimate. Keep the original labels, tabs and row order. Paste values only. Use JSON for inputs that exceed Excel's numeric precision.

```sh
python scripts/cost-estimates/workload_sheets.py estimate ../team.xlsx --output ../estimate.json
```

Add `--live` to verify retail prices against Azure. The estimator reads the entries directly and rechecks them. In the JSON report, look for `issues` at the top level and inside each workload. Each issue gives the cell and the action to take. For example, `'IBM MQ'!D9` needs the WS1 worker-hours. An incomplete form can return a known subtotal. Its full total stays empty until all issues are resolved. The exit codes are 0 for complete, 1 for incomplete and 2 for file or command errors. Results stay separate because workloads can share capacity and allowances.

## Try an incomplete estimate

```sh
python scripts/cost-estimates/workload_quote.py list
python scripts/cost-estimates/workload_quote.py estimate scripts/cost-estimates/quote-example.json
```

The [sample request](quote-example.json) assumes 100 billable events per second for 30 days, spare East US 2 Standard Event Hubs capacity and no additional Capture charge. That is 259,200,000 events. The [Standard ingress meter](optional-rates.csv) charges $0.028 per million. The result is **$7.26** for ingress, from $7.2576 before rounding. A [billable event](https://azure.microsoft.com/en-us/pricing/details/event-hubs/) uses up to 64 KB. Larger payloads can consume multiple units.

Read `issues` first. Replication and transfer each need a quantity, rate and source. The sample deliberately returns exit code 1, `knownSubtotalUSD` of `"7.26"` and `totalUSD` of `null`. The response retains the meter IDs, units, tiers and price evidence for the parts that could be priced.

To try a complete calculation, copy the sample outside the repository and replace the two unresolved entries under `inputs` with the following fictitious values. The $25 is a test value only.

```json
{
  "replication": {"quantity": 1, "unitUSD": "25.00", "source": "Synthetic monthly allocation"},
  "transfer": {"quantity": 0, "source": "Already covered in this example"}
}
```

Run `estimate` on the copy. It returns **$32.26** and exit code 0. This is the total within the listed scope. It does not validate an agreement, certify a full production bill or include tax.

## Enter your own values

```sh
python scripts/cost-estimates/workload_quote.py template ibm-mq --basis incremental --output ../mq-input.json
python scripts/cost-estimates/workload_quote.py estimate ../mq-input.json --live --output ../mq-result.json
```

Fill in the JSON between commands. Replace `ibm-mq` with any ID below or its full repository path. The case selects an explicit set of services, SKUs and supported regions. Confirm that these match your deployment. A different product or region requires its own verified mapping. The CLI also accepts a single JSON object on standard input with `estimate -`.

1. Pick **standalone** to include provisioned capacity for a new environment or **incremental** to include just the change to an existing environment. For incremental estimates enter only extra worker, throughput or node hours. A value of zero requires sufficient existing capacity. Charge new usage even when capacity fits. Never add the full parent estimate to a standalone quote.
2. Read `scope`, `description` and `unit` in the generated form. Enter nonnegative monthly `quantity` values in the indicated unit. Leave unknowns as `null`. Send whole counts for discrete operations. Plain decimal strings and JSON numbers support up to 16 integer digits and 12 fractional digits. Enter raw event or operation counts. The estimator converts them to millions or groups of 10,000 as required.
3. For tiered meters enter `prior` in the same unit as `quantity`. Include only usage already allocated to others in the same pricing scope and period. For 10 GB of East US logs, prior usage of 0 GB yields $11.50, while 5 GB already used yields $23.00. Enter paid retained GB-months separately, after included retention.
4. For a supplied charge provide `quantity`, `unitUSD` and a short `source` reference. Use one unit for a full monthly allocation. Divide annual rates by 12 before entry. If the charge is already covered, enter a zero quantity and explain the coverage in `source`. A positive quantity with a covered rate requires an explicit zero price and reference. Check entitlement and quote validity with the owner. Keep one-time fees separate. For dated vendor adjustments to an existing inventory see the [supplement guide](SUPPLEMENTAL.md).
5. Resolve each issue at the reported field. The tool flags missing, invalid and unknown entries. A lookup failure withholds the entire affected line, including linked meters. For example, a WS1 worker needs CPU and memory. Other lines remain visible. `knownSubtotalUSD` stays null if no lines were priced. `totalUSD` remains null until every issue is resolved.

**Exit codes** are 0 for success, 1 for a usable incomplete estimate and 2 for a request or file error. Commands print to standard output unless given `--output`. The CLI will not overwrite a file.

## How the price query works

The default uses the [December 13, 2026 snapshot](RATE_WATCH.md). [Rate lookup](quote_rates.py) checks meter, region, unit, SKU and effective dates. It prices only the part of each tier consumed by this workload. Charges are summed before rounding to cents. Positive subtotals below a cent retain their precision. `lines` and `meters` retain the calculation details.

With `--live`, the same query must also match the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices). Only public region and meter identifiers are used in price requests. User quantities, files, quote references and costs stay local. Missing tiers, rate changes, ambiguous matches or network failures leave an issue on that line. Review [rate changes](RATE_WATCH.md) before updating the snapshot. Live mode does not update the repository or choose a cheaper SKU automatically.

## Compare the examples

```sh
python scripts/cost-estimates/workload_quote.py template cdc --basis standalone --size M
python scripts/cost-estimates/workload_quote.py compare cdc
python scripts/cost-estimates/workload_quote.py check
```

[All 128 examples](../../catalog/cost-workload-quotes.csv) combine 16 cases, two cost bases and [four sizes](SIZING.md). The optional `--size` flag fills illustrative retail quantities, assumes no previous shared usage and leaves private rates blank. Without that flag the form starts blank. The `example` label records the starting size. Editing this label never rescales the request. Generate a new form to change presets.

Medium uses 730 hours for an average month of fixed capacity and a 30-day window for traffic. S, M, L and XL scale variable quantities by 0.25, 1, 4 and 10. They hold fixed capacity constant, including the four-hour SAP rehearsal. Incremental examples assume existing fixed capacity has room. Confirm throughput and high availability separately. Results are independent comparisons. Do not sum cases, sizes or cost bases.

| ID | What the retail query covers | What to check first |
|---|---|---|
| [cdc](../../data/event-hubs-kafka/mainframe-cdc/terraform/hub.tf) | Standard throughput, ingress and optional Capture | The [parent](../../data/event-hubs-kafka/examples/cost-estimate/README.md) enables Capture. A new hub can share its namespace. Medium uses 10 billable events per second. |
| [tic-export](../../security/zero-trust-network-firewall/tic-export/README.md) | Premium firewall hours, Standard throughput and ingress | The test uses East US 2 and a dedicated namespace. Verify processing, export and collector charges. |
| [ibm-mq](../../integration/logic-apps-standard/ibm-mq/terraform/inbox.tf) | WS1, Hot LRS blob storage, writes, reads and queue Class 1 operations | One fresh successful workflow writes and reads one receipt and sends one queue message. Add retries and other workflow activity. |
| [ims](../../database/sql-managed-instance/ims-rehost/README.md) | General Purpose Gen5 compute and SQL licensing | Use the four-core parent only for license-included pricing. Check Raincode, batch workers, extra storage and backup. |
| [zos](../../database/sql-database-security-module/zos-oltp/README.md) | East US SQL S0 and a conditional Linux D4s v3 worker | Validate the AKS pool, private access and gateway. Enter database hours, billed in days. |
| [sap](../../industry/sap-on-azure/suse-automation/profile.example.json) | One development host per role using the [parent sizes](../../industry/sap-on-azure/examples/cost-estimate/README.md) | Enter simultaneous hours for all three hosts once. Check SUSE, SAP, media, disks and HA independently. |
| [skytap](../../hybrid/azure-migrate/skytap-power/terraform/landing.tf) | Hot LRS staging storage, read and write requests | Large images may require many requests. Obtain Power, OS and migration pricing separately. |
| [aks-release](../../devops/cicd-pipeline-azure-devops/examples/aks-release/README.md) | D4s v3 worker and Standard registry hours across both targets | Confirm the target SKUs. The pipeline parent's App Service price cannot establish AKS costs. |
| [network-security](../../networking/network-security-module/terraform/main.tf) | East US Analytics ingestion and paid retention | Check workspace routing, optional DDoS coverage and flow logs. |
| [avd-local](../../compute/azure-virtual-desktop/azure-local/main.tf) | [Active session-host vCPU time](https://learn.microsoft.com/en-us/azure/virtual-desktop/azure-local-overview) and monitoring | Confirm Azure Local, SMB and eligible user coverage. |
| [xdr](../../security/microsoft-defender-for-cloud/xdr/products.json) | Simplified Sentinel analysis | Exclude free tables. Avoid overlapping [Sentinel and Analytics ingestion](https://learn.microsoft.com/en-us/azure/sentinel/billing). |
| [exchange](../../security/pim-conditional-access/exchange-pilot/README.md) | Optional log ingestion and retention | Price each uncovered user once after checking suite entitlements. |
| [vending](../../governance/enterprise-scale-landing-zone/examples/subscription-vending/README.md) | Assumed central monitoring | Replace the workload allocation with a reviewed inventory subtotal. A budget threshold gives no consumption figure. |
| [benchmark](../../security/defender-for-cloud/workload-benchmark/README.md) | P2 server and Storage Standard hours, excess transactions and scanned GB | Only use for [Azure portal plan pricing](https://azure.microsoft.com/en-us/pricing/details/defender-for-cloud/). [Defender portal management](https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-portal/plan-management-changes-defender-portal) bills in workload units. |
| [connected](../../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/connected/main.tf) | Conditional Managed Redis Balanced B3 with two HA nodes | The host is supplied externally. Confirm it really uses that service. |
| [edge](../../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge/main.tf) | Site-provided rates only | The journal runs in the local cluster. Supply storage, node hours and relay allocations. No Azure cache is provisioned by this recipe. |

To regenerate after a reviewed change, run `compare` without a case and use `--output` with a new CSV filename. Review the differences before replacing the tracked report. Run `check` and the [public cost tests](README.md).
