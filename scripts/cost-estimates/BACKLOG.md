# Remaining Azure Pricing Calculator comparisons

The [worklist](../../catalog/cost-calculator-backlog.csv) groups every **retail-only** row in the [coverage report](../../catalog/cost-validation.csv) by its exact billing inputs. It includes S, M, L and XL. Reviewed discrepancies have a separate [log](calculator-differences.csv) and appear as `DifferentRows` in coverage. A blocked deployment has no priced rows and stays on the [input checklist](../../catalog/cost-blockers.md).

## Pick a comparison

- Filter for blank `CalculatorLimit` to find comparisons without a recorded input restriction. `LimitReviewed` dates each [known limitation](calculator-limits.csv). A quantity that changes when you leave an input field cannot verify the original charge. Keep the retail calculation and check again if the calculator changes.
- Start at the top to cover the most rows with one comparison. Ties favor the higher monthly price. For the largest individual charges, sort by `MonthlyUSD` descending. Filter `MRows` above zero to prioritize medium examples.
- `MonthlyUSD` is the [offline retail calculation](independent_prices.py) for **one** occurrence of the listed inputs. It sums the related meters before rounding. Never multiply by the number of matches or sum unrelated scenarios. A zero charge still needs a calculator check.
- `RetailOnlyRows` counts all inventory rows awaiting this comparison across sizes. The four size columns break down that count. One configuration can require several rows, such as a private endpoint and its traffic. `Resources` counts distinct deployment and billing address pairs across sizes. `Deployments` counts distinct paths listed in `AffectedPaths`.

## Check a configuration

1. Open `<Path>/examples/cost-estimate/README.md` and the adjacent inventory. `Path`, `Size` and `Resource` select one example, preferring M when possible. Keep the `#` suffix when the field selects a separately billed component.
2. Enter the full `Inputs` in the [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) using the [comparison assumptions](VALIDATION.md#reproduce-the-calculator-sample). These quantities already include the size adjustment. For multiple regions or services, the JSON preserves which quantities belong together.
3. Record a verified match in [calculator-checks.csv](calculator-checks.csv). Copy the six selection fields `Service`, `Region`, `Path`, `Size`, `Resource` and `Inputs`. Record the observed price, date, configuration and exclusions independently. Enter each excluded charge in `ExcludedUSD` using ` + ` between amounts, for example `0.23 + 0.07` for SQL data and log storage. Leave it empty for a full product comparison. The selected amount plus those lines must equal the observed product total. Keep unavailable products or quantities on the worklist. For a verified difference, record the same six fields, observed price, unrounded retail charge and supporting evidence in the discrepancy log. Move it to the matches only after rechecking both inputs and results.
4. Check the calculator's annual amount as well as the monthly display when comparing fractional rates. Record the annual amount for the selected charge in `ComparableAnnualUSD`. Leave it blank if the calculator only supplies a monthly amount or the product's annual total includes other charges. In the discrepancy log, `CalculatorUSD` and `RetailUSD` are monthly. Use `CalculatorAnnualUSD` for an observed annual amount. Compare it with twelve times the unrounded retail charge. An annual difference alone is enough to keep a group out of the matches.
5. When the calculator cannot represent the exact inputs, copy the worklist's `Inputs` field unchanged to [calculator-limits.csv](calculator-limits.csv). Record the date and describe the field, behavior and any substitution. The report keeps those rows in the retail-only counts. Remove that entry when recording an exact comparison or revising the inputs. The checks reject duplicate or stale entries.

Use the [public test environment](AUTOMATION.md#reproduce-a-run) and run from the repository root after updating observations.

```sh
python scripts/cost-estimates/calculator_coverage.py
python scripts/cost-estimates/calculator_backlog.py
python scripts/cost-estimates/example_prices.py
python scripts/cost-estimates/run_tests.py --public
```

These commands need no Azure account. They regenerate the coverage report, worklist and [Terraform example comparison](EXAMPLES.md), update the [validation guide](VALIDATION.md), then verify the matched and remaining rows against the source inventories. A header-only worklist means every priced group has a recorded comparison. Check the [discrepancy log](calculator-differences.csv) for differences. Unpriced services and actual usage still need review.
