# Pricing regression checks

The [workflow](../../.github/workflows/pricing-regression.yml) checks the published partial estimates without deploying resources or changing the catalog. It uses GitHub-hosted Linux runners with read-only repository access. It needs no Azure credentials.

| Trigger | Inventory and calculator inputs | Retail rates |
| --- | --- | --- |
| Pull request or push to `main` | Public test suite | Saved files only |
| Tuesday at 07:23 UTC or manual run | Public test suite | Saved files and the live Azure Retail Prices API |

The [first manual run on main](https://github.com/cterpening/AzureArchitecture/actions/runs/49434711251) passed both jobs, including all 339 live rate checks. For an on-demand comparison, open **Actions → Pricing regression → Run workflow** and select the branch to check. The two jobs run independently so a failed inventory check still leaves a rate report.

After the public suite passes, the Actions summary shows the verified calculator coverage for the catalog and the separate Terraform examples. A warning flags configurations with neither a comparison nor a documented calculator limitation. Review the [worklist](BACKLOG.md) for the exact inputs. Known differences stay visible in the summary.

## What a passing run covers

- The [charge tests](test_charge_guard.py) rebuild mapped inputs from Terraform and compare them with published inventories. They also count specific network, VMware, SignalR, DDoS, SAP and WAN charges independently. An unmapped resource can still have a cost.
- The [workbook check](test_comparison_workbook.py) compares all 17 fields in every Excel table row with the CSV, including dates, numeric amounts and blanks. Refresh both files when the medium estimates change.
- The public suite verifies recorded [calculator inputs](calculator-checks.csv) against their resource, region and size, and rebuilds [coverage](../../catalog/cost-validation.csv) in memory. The [independent calculation](INDEPENDENT.md) checks every published amount and each observed comparable price. The suite also verifies the [worklist](BACKLOG.md) and reconstructs [selected example subtotals](VALIDATION.md#high-cost-calculator-comparisons) at all four sizes from the saved comparisons. Changes to a sampled configuration require a fresh manual observation.
- The [Terraform example tests](test_example_prices.py) apply each tracked native example on its own. They rebuild the [comparison](../../catalog/cost-terraform-examples.csv) for all four sizes and verify the [additional calculator observations](example-checks.csv).
- The [rate check](RATE_WATCH.md) reads the catalog, the SignalR pilot, usage, optional and Terraform example rates, and the replication and retention fixtures. It checks each schedule at midnight UTC on the audit date. Live runs also compare USD Consumption meters, product identities, tier boundaries, units, prices and effective dates against the API.

The public runner cannot access the private estimator. It logs the exact integration tests omitted by [`--public`](run_tests.py). All other discovered tests run, including new ones. **Before publishing estimates, run the full local suite** to compare every meter, billed quantity, rate band and amount against the estimator used to publish the examples.

## Reproduce a run

From the repository root, use Python 3.11 or newer in a disposable virtual environment. These commands install public packages and then run without querying Azure.

```sh
python -m pip install --only-binary=:all: python-hcl2==7.3.1 PyYAML==6.0.3 openpyxl==3.1.5
python scripts/cost-estimates/run_tests.py --public
python scripts/cost-estimates/rate_watch.py --offline --json ../rates-offline.json
```

For a live comparison, omit `--offline`.

```sh
python scripts/cost-estimates/rate_watch.py --json ../rates-live.json
```

For a full offline replay, use the [estimator revision recorded with the estimates](README.md) in a sibling checkout. Run this only on trusted code in an environment with access to that checkout. The default test command requires the estimator and fails if it is missing.

```sh
python -m pip install -e ../AzureCostEstScripts python-hcl2==7.3.1 PyYAML==6.0.3
python scripts/cost-estimates/run_tests.py
```

## Investigate a result

Open the run summary and download **pricing-rates** within 14 days. Use the source line, regional meter ID, SKU and tier in `rates.json` to [review the result](RATE_WATCH.md). The workflow annotates rates expiring within 60 days. An expired or changed rate fails the check. An incomplete audit also fails, even when the available records match.

To reproduce an expiry boundary, add `--offline --as-of YYYY-MM-DD`. The live API cannot reliably reconstruct an earlier quote. Keep the original snapshot for historical replay. Review proposed changes with the [validation notes](VALIDATION.md), refresh affected observations and rerun both the full suite and the live comparison.
