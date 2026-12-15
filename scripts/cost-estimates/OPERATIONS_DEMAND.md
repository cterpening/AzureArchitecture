# Operating quantities for 11 limited estimates

The [offline comparisons](operations_demand.py) describe work that could affect spend alongside the existing Analytics Logs examples. A zero means the checked-in starter defines none of that activity. Actual usage and cost remain unknown. Each row in the [workload ranges](../../catalog/cost-workload-ranges.csv) identifies its source and exclusions. Choose one scenario per driver.

| Starter | What the source configures | Illustrative demand |
|---|---|---|
| [Dashboard](../../devops/azure-dashboard/terraform/azure-dashboard.tf) | Empty lens with a 24-hour lookback | 100 views generate zero tile queries. Adding one query tile gives 100 queries without refresh. |
| [Workbook](../../devops/monitor-workbooks/terraform/workbooks.tf) | Title and one-hour time selector | 100 opens generate zero queries. Adding two queries gives 200 executions. Measure scanned bytes and check each table plan separately. |
| [Monitor Logs](../../devops/azure-monitor-logs/terraform/monitoring.tf) | A 90-day workspace shared by [VM and container solutions](../../devops/azure-monitor-logs/terraform/azure-monitor-logs.tf). The 30-day variable is unused. | At 1 GB/day from each active source, VM data alone retains 90 GB, or 180 GB with container data. These are steady-state gross volumes before any table overrides or included days. |
| [Service Health](../../devops/service-health-alerts/terraform/servicehealth.tf) | Three alert rules covering four event types and one email receiver | One matching incident gives one email attempt. One event of each type gives four. A regional filter does not multiply the count. |
| [Chaos Studio](../../devops/chaos-studio/terraform/chaos_studio.tf) | One minute of delay and no selected targets | 30 runs give 30 delay minutes and zero target-minutes of faults. Adding a one-minute fault on two targets per run gives 60 target-minutes. |
| [Image Builder](../../devops/image-builder/terraform/imagebuilder.tf) | One shared image destination in the template region | Allow 30 temporary VM-minutes per attempt. One success gives 30 minutes and one retained regional version. Two successes and a failed attempt give 90 minutes and two versions. Measure replica sizes separately. |
| [Dev Box](../../devops/azure-dev-box/README.md) | Dev Center project without a pool or assigned boxes | For an eligible existing deployment before retirement, one assigned box could run 160 hours over 20 working days or 730 continuously. Storage may persist while powered off. |
| [Deployment Environments](../../devops/deployment-environments/terraform/deployment_environments.tf) | Project without a deployed environment | If the [single Linux container group template](../../compute/azure-container-instances/bicep/main.bicep) is added to a catalog, one environment for eight hours gives eight group-hours. Two simultaneous environments in separate resource groups give 16. The Dev Box quota applies only to boxes. |
| [DevTest Labs](../../devops/devtest-labs/terraform/devtest-labs.tf) | Five VMs per user allowed, including Standard_B2s. The policy creates no VMs. | One or five B2s VMs at eight allocated hours for 20 days give 160 or 800 VM-hours. Check retained disks separately. |
| [Lab Services](../../devops/lab-services/README.md) | Five seats on an eligible existing lab before retirement | At ten hours per student, one or five occupied seats give 10 or 50 seat-hours. The [architecture example](../../devops/lab-services/ARCHITECTURE.md) supplies the ten hours. Terraform sets capacity only. Check template and idle time separately. |
| [Backup Vault](../../disaster-recovery/backup-vault/terraform/backup-vault.tf) | 30 days of operational blob retention with no account attached and no vaulted schedule | One attached account generating 1 or 10 GiB/day of distinct prior data gives 30 or 300 GiB over the window in source storage. Check shared blocks, deleted data and change feed separately. |

Run from the repository root in the [public test environment](AUTOMATION.md#reproduce-a-run). Both commands run locally.

```sh
python scripts/cost-estimates/operations_demand.py
python -m unittest discover -s scripts/cost-estimates -p test_operations_demand.py
```
