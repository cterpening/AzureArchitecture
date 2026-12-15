# Pod requests on existing AKS clusters

These four starters use existing clusters. Their templates establish how much CPU and memory the workloads request. The cost of additional nodes depends on available cluster capacity and scheduling. The [offline tool](aks_workloads.py) leaves every workload's `monthlyUSD` unknown and keeps these examples outside the published cost scenarios.

## A 730-hour month

Each row assumes the indicated replica count stays in place for the entire month. Choose one agent count and one release engine. The two delivery examples each assume that staging and production both remain deployed in distinct targets.

| Workload | Replicas across targets | CPU per pod | Memory per pod | Requested vCPU-hours | Requested GiB-hours |
|---|---:|---:|---:|---:|---:|
| [Agent factory](../../ai-ml/azure-ai-foundry-agent-baseline/agent-pool/workload.yaml) at initial count and autoscaler minimum | 2 | 250m | 256 MiB | 365 | 365 |
| Agent factory at autoscaler maximum | 10 | 250m | 256 MiB | 1,825 | 1,825 |
| [GitOps](../../compute/aks-baseline/examples/gitops/config/base/deployment.yaml), one release page per overlay | 2 | 10m | 16 MiB | 14.6 | 22.8125 |
| [SQL terminal](../../database/sql-database-security-module/zos-oltp/workload.yaml) | 2 | 100m | 128 MiB | 146 | 182.5 |
| [Pipeline manifests](../../devops/cicd-pipeline-azure-devops/examples/aks-release/deploy.json), one per stage | 2 | 10m | 16 MiB | 14.6 | 22.8125 |
| [Pipeline Helm chart](../../devops/cicd-pipeline-azure-devops/examples/aks-release/chart/templates/app.yaml), two per stage | 4 | 10m | 16 MiB | 29.2 | 45.625 |

Multiply replicas by hours, then by requested millicores divided by 1,000 or requested MiB divided by 1,024. The agent autoscaler bounds give two sustained scenarios. For varying counts, calculate each interval and add the results for that workload. Resource limits and actual utilization are separate quantities.

- [Flux](../../compute/aks-baseline/examples/gitops/terraform/main.tf) reconciles two overlays. Choose either Terraform or Bicep. The figures exclude Flux controllers.
- The [pipeline](../../devops/cicd-pipeline-azure-devops/examples/aks-release/azure-pipelines.yml) defaults to manifests. The Helm alternative also runs one temporary 10m, 16 MiB verification job per install or upgrade. Use observed runtime to measure those jobs. The 600-second cleanup timer starts after completion.
- The rows exclude rollout overlap, build agents, registries, AKS management, disks, ingress, telemetry and downstream services such as SQL, Cosmos DB, search and model inference.

## Reproduce or vary the inputs

Use the [public test environment](AUTOMATION.md#reproduce-a-run) and run from the repository root. The tool reads the local templates and prints JSON.

```sh
python scripts/cost-estimates/aks_workloads.py
python scripts/cost-estimates/aks_workloads.py --hours 8 --agent-replicas 7 --stage production
python scripts/cost-estimates/aks_workloads.py --extra-node-hours 730
python -m unittest discover -s scripts/cost-estimates -p test_aks_workloads.py
```

`--hours` accepts 1–730 whole hours for all rows. `--agent-replicas` selects one sustained count from 2 through 10. `--stage staging` or `--stage production` selects a single target in each delivery example. The second command gives 14 requested vCPU-hours and 14 GiB-hours for the factory, and 0.16 vCPU-hours and 0.25 GiB-hours for the production Helm deployment.

## Conditional GitOps node cost

The [GitOps starter](../../compute/aks-baseline/examples/gitops/README.md) explicitly supports the parent cluster. Its [user pool](../../compute/aks-baseline/terraform/aks-cluster.tf) [defaults](../../compute/aks-baseline/terraform/variables.tf) allow 3–10 Linux Standard_D4s_v3 nodes in East US 2. The [parent inventory](../../compute/aks-baseline/examples/cost-estimate/inventory.csv) already includes three user nodes.

If scheduling the workload actually adds a fourth user node, supply its own 1–730 whole hours with `--extra-node-hours`. At the [December 13, 2026 USD retail rate](../../catalog/cost-rates.csv) of $0.192 per VM-hour, 730 hours costs **$140.16 for additional compute alone**. The tool reports this separately as `conditionalCompute`. It assumes no disk price, discounts or other incremental charges. Verify node history, pending pods, allocatable capacity, placement constraints and ownership before assigning this spend. Do not count a VM already included in another estimate or infer a fraction of a VM bill from CPU requests.
