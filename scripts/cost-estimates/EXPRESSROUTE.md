# ExpressRoute private peering

The [Terraform circuit](../../networking/expressroute-vpn-coexist/private-peering/terraform/main.tf)
uses Standard Metered Data. The [test fixture](../../networking/expressroute-vpn-coexist/private-peering/terraform/tests/peering.tftest.hcl)
supplies **200 Mbps** and placeholder carrier details. One full circuit-month costs **$145**
in each of the four commercial billing zones. The catalog uses Zone 1 for that common fee.
Confirm the bandwidth and peering site's zone with the carrier before adding traffic.
The resource group's East US 2 test location cannot establish the billing zone.

## Estimate outbound traffic

From the repository root, substitute the confirmed zone and monthly GB leaving Azure.
This Zone 3 example adds $140 to the published $145 circuit charge.

```sh
python scripts/cost-estimates/expressroute.py --zone 3 --outbound-gb 1000
```

Use `outboundUSD` to supplement the catalog. The returned `monthlyUSD` already includes the circuit.
Annual USD assumes twelve identical months. [Microsoft's metered plan](https://azure.microsoft.com/en-us/pricing/details/expressroute/)
includes inbound traffic and charges for all outbound GB. The script uses matching circuit and transfer
SKU IDs from the 2026-12-13 [catalog](../../catalog/cost-rates.csv) and [supplemental rates](optional-rates.csv).

## Calculator observations on December 15, 2026

The [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) used one Standard
200 Mbps circuit, Metered Data, Global Reach off and **zero VNet gateway hours**. The default Standard
East US gateway at 730 hours added $138.70 per month. The template references an existing gateway.
The comparison excludes that gateway, provider fees, monitoring and any other connectivity charges.

| Commercial zone | USD per outbound GB | 0 GB monthly / annual USD | 1,000 GB monthly / annual USD |
| --- | ---: | ---: | ---: |
| 1 | 0.025 | 145 / 1,740 | 170 / 2,040 |
| 2 | 0.050 | 145 / 1,740 | 195 / 2,340 |
| 3 | 0.140 | 145 / 1,740 | 285 / 3,420 |
| 4 | 0.100 | 145 / 1,740 | 245 / 2,940 |

[Offline tests](test_expressroute.py) replay all eight observations, verify the fixture and reject
unsupported circuits. The 1,000 GB cases are illustrative. Actual transfer volume is unknown.
