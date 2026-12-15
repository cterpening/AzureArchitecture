# Checking the published Azure rates

Run from the AzureArchitecture root with Python 3.11 or later. The check uses only
the standard library. It needs no Azure sign-in, subscription or deployment.
It leaves the historical CSV files and estimates unchanged.

```sh
python scripts/cost-estimates/rate_watch.py --offline --as-of 2026-12-13
python scripts/cost-estimates/rate_watch.py --json ../rate-watch.json
python -m unittest discover -s scripts/cost-estimates -p "test_rate_watch.py"
```

The first command checks local structure and validity at the published snapshot.
The second compares against the public API. Both print a summary and accept
`--json PATH` to save a report. The tests use local fixtures and simulated pages.

- `--offline` makes no network requests. It checks currencies, price types, IDs,
  decimal values, timestamps, duplicate bands, the zero tier and consistency
  across tiers. It cannot tell whether Microsoft changed or removed a rate.
- `--as-of YYYY-MM-DD` evaluates rates at 00:00 UTC on that day. The default is
  the current UTC date. A live run only sees the records Azure returns today.
  A date override cannot recover withdrawn rates or predict replacements.
- `--warn-days N` includes end dates up to N calendar days away. The default
  is 60. A rate is valid from its start timestamp until just before its end.
  An end at midnight UTC makes the rate expired on that day.

## What is checked

| File | Records in the December 2026 snapshot |
| --- | ---: |
| [Catalog](../../catalog/cost-rates.csv) | 287 |
| [SignalR](../../web/signalr-realtime/examples/cost-estimate/retail.csv) | 5 |
| [Usage](usage-rates.csv) | 34 |
| [Optional charges](optional-rates.csv) | 15 |
| [Terraform example inputs](example-rates.csv) | 3 |
| [Replication](pilots/fixtures/replication-rates.csv) | 4 |
| [Retention](pilots/fixtures/retention-rates.csv) | 3 |

On December 15, 2026 UTC the live check matched all 351 records across 288
schedules, with four expiry warnings. Each schedule is specific to one file,
region, meter ID, SKU ID and meter name. Multiple names can share an ID and SKU.
The same tier stored in two files is checked in both. All pinned tiers in one
schedule must start together. The check uses only the latest active revision
of each live schedule. If that revision omits any tier still active in an older
revision, the schedule is ambiguous and the check fails.
It compares unrounded decimal prices against both Azure price fields, plus
the unit, effective timestamps, product ID, service, product and SKU names.
Conflicting rows with the same latest start require review.

For Azure Cache for Redis Standard and Premium, a live `nonprimary` finding
also fails the check. The API still lists older whole-cache prices under the
same SKU IDs as the primary per-node meters. See the [Redis comparison](VALIDATION.md#redis-node-counts).
Other products can share a single meter across regional entries. Check
the regional SKU and unit before substituting a different meter.

The [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices)
queries use version `2023-01-01-preview` and request USD Consumption prices for
up to 16 meter IDs per region. The client follows up to four pages per query
on the Azure prices endpoint, allows four attempts per page with a 30-second
socket timeout, and stops after 64 requests including retries. A failed lookup
leaves the live comparison incomplete. No missing rates are inferred from a
partial response.

## Refreshing the offline baseline

The public test suite compares each file with its own SHA-256 digest in
[test_rate_watch.py](test_rate_watch.py). It sorts normalized meter identities,
product and SKU metadata, units, exact tier minima and prices, and UTC start
and end times. Reordering rows or changing decimal formatting leaves the
digest unchanged. Dropping a meter or tier, editing a price or clearing an
expiration changes the digest, even if the remaining rows pass `--offline`.

For an intentional snapshot refresh, inspect the CSV changes, verify the
complete schedules against Azure and rerun the affected estimates. Print the
new digests from the repository root with the following command.

```sh
python -c "import sys; sys.path.insert(0, 'scripts/cost-estimates'); import test_rate_watch as t; print(t.snapshot_digests())"
```

Replace only the reviewed entries in `PINNED_SHA256` and rerun the tests above.
Include the corresponding CSV updates and validation results in the same review.

## Interpreting a run

| Exit | Meaning | Next step |
| ---: | --- | --- |
| 0 | Checks passed, possibly with `expiring` warnings | Verify a successor or a revised end date before using the rate past expiry. |
| 1 | Expired or future rates, missing or reassigned meters, ambiguous matches, or changed tiers, units, prices or metadata | Inspect the reported CSV line and full schedule. Recheck affected estimates and [calculator observations](VALIDATION.md) before publishing a new snapshot. |
| 2 | Invalid inputs, file error or incomplete API check | Correct the input or retry the lookup. The run cannot establish a match. |

The JSON report includes the audit date, mode, source counts, request count,
exit code, counts by finding kind and each affected file, line and meter.
Schedule-wide findings point to the zero tier. One record can have multiple
findings. A failed lookup adds an `error` field.

Four East US 2 VM rates expire on January 31, 2027 at 23:59 UTC. Review
[B2s](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md),
[D11 v2/DS11 v2](../../data/azure-data-explorer/examples/cost-estimate/README.md),
the [optional DS3 v2 instance](EXAMPLES.md) and
[F8s v2](../../industry/gaming-backend/examples/cost-estimate/README.md)
before projecting beyond that date. Rehearse the failure locally with
`--offline --as-of 2027-02-01`.

Coverage is limited to rates present in the seven files. A successful live check
does not verify resource selection, usage assumptions, discounts, private
charges or the total shown by the Azure Pricing Calculator.
