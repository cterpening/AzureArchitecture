# Optional Azure sandbox costs

The [default sandbox](../../governance/azure-sandbox/examples/cost-estimate/README.md) reserves a Bastion subnet. Its [example variables](../../governance/azure-sandbox/terraform/terraform.tfvars.example) add the peered application network. Neither turns on Bastion or a VM.

The [Terraform tests](../../governance/azure-sandbox/terraform/tests/sandbox.tftest.hcl) describe three additional configurations. Each row below is a **separate partial monthly estimate** in East US 2, using USD retail rates effective December 13, 2026. Each size already includes the allocated infrastructure, the log example and the peering example. Choose one configuration and one size. Adding any other row or the published subtotal would count shared charges twice.

| Mock plan | Allocated USD | S | M | L | XL |
|---|---:|---:|---:|---:|---:|
| `staged_management` | 215.35 | 215.36 | 229.19 | 312.11 | 477.95 |
| `private_jump` | 285.43 | 285.44 | 299.27 | 382.19 | 548.03 |
| `linux_workload` | 326.73 | 326.74 | 340.57 | 423.49 | 589.33 |

## Reproduce or change VM hours

Run [sandbox_costs.py](sandbox_costs.py) offline from the repository root with the [public test dependencies](AUTOMATION.md#reproduce-a-run). The script reads the named plan's literal module switches and the resource declarations. It skips the SSH key and operator ID. It runs no Terraform commands.

```sh
python scripts/cost-estimates/sandbox_costs.py staged_management
python scripts/cost-estimates/sandbox_costs.py private_jump --size L
python scripts/cost-estimates/sandbox_costs.py linux_workload --size M --vm-hours 160
```

The last command gives **$285.85**. Reducing VM allocation to 160 hours saves $54.72 while Bastion, addresses, the NAT gateway and the data disk stay allocated. Use 0–730 billable VM hours for a representative 730-hour month. A [stopped, allocated VM](https://learn.microsoft.com/en-us/azure/virtual-machines/states-billing) still incurs compute charges. Exclude deallocated time. The staged profile has no VM.

The JSON lists each resource once. Each meter shows its ID and pairs of quantity and USD per unit for each tier. The result retains decimal precision and rounds the combined estimate to cents at the end.

## What the price covers

- [Staged management](../../governance/azure-sandbox/terraform/main.tf) has one Standard Bastion gateway at $0.29/hour and one static Standard IPv4 address at $0.005/hour. [Base pricing](https://azure.microsoft.com/en-us/pricing/details/azure-bastion/) includes both [default scale units](https://raw.githubusercontent.com/hashicorp/terraform-provider-azurerm/v5.16.0/website/docs/r/bastion_host.html.markdown).
- The private jump profile keeps these resources and adds one Linux `Standard_D2s_v5` VM at $0.096/hour. Its network interface uses a private address.
- The [Linux workload](../../governance/azure-sandbox/terraform/linux-workload.tf) uses that same VM. It adds one Standard NAT gateway at $0.045/hour, one more static IPv4 address and a 32 GiB Premium SSD P4 LRS data disk at $4.8001/month.
- M assumes 10 GB of Log Analytics ingestion once per workspace, with the entire 5 GB allowance available. The remaining 5 GB cost $2.76/GB. M also assumes 1 GB each way on the peering. Ingress and egress at each end total four GB of charges at $0.01/GB. S, L and XL multiply both usage quantities by 0.25, 4 and 10 before the allowance.

The [optional schedule](optional-rates.csv) supplies the Standard Bastion gateway. The [main catalog](../../catalog/cost-rates.csv) supplies the other meters, including the global NAT and peering rates.

**Still to price** are the Standard SSD LRS OS disk, billed disk operations, backups, snapshots, NAT data processing, Bastion outbound data, other transfer and additional log ingestion. The VM uses the latest Ubuntu 24.04 server image without a disk size override. Check the actual OS disk capacity before selecting its billed tier. Replace the sample traffic and logs with expected usage, and check how much of the log allowance is available.

## Bastion calculator check

On December 15, 2026 the Azure Pricing Calculator showed $211.70 per month ($2,540.40 per year) for Standard Bastion in East US 2 at 730 hours with no outbound traffic or additional scale units. The field asks for **additional** units. Entering two there adds $204.40 a month on top of the included capacity. Only the base fee applies to these test plans.
