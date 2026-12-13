# Health endpoint monitoring

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Terraform and Bicep provision a Linux App Service plan (S1 by default) and HTTPS-only Node.js 24 web app with a system-assigned identity and Always On. App Service probes `/health` by default and uses ten failed pings as its eviction threshold. Deploy an application that returns HTTP 200 on the selected path when healthy.

With monitoring enabled, a workspace-based Application Insights component receives standard availability tests every five minutes from three probe locations. Each test waits up to 30 seconds for HTTP 200 and requires at least seven days of certificate validity. A severity 1 metric alert checks the 15-minute average every five minutes and fires below 99% by default. The action group routes notifications to a configured email receiver. Web app diagnostics go to Log Analytics. [Health endpoint pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring) · [Standard availability tests](https://learn.microsoft.com/en-us/azure/azure-monitor/app/availability-standard-tests)

## Terraform

Terraform creates a resource group. Set `ARM_SUBSCRIPTION_ID` for AzureRM 4, then run from the starter directory. Supply an actual team address for the action group.

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform test
terraform -chdir=terraform plan -var="workload=myapp" -var="alert_email=ops@your-domain.example"
```

## Bicep

Use an existing resource group. Confirm the name, plan SKU and region before deployment. Bicep creates an empty action group by default. Supply `alertEmail` for delivery to a mailbox.

```sh
bicep build bicep/main.bicep
python bicep/tests/validate.py --bicep bicep
az deployment group what-if --resource-group <resource-group> --template-file bicep/main.bicep
```

| Terraform | Bicep | Default |
| --- | --- | --- |
| `location` | `location` | `eastus2` |
| `environment` | `environment` | `prod` |
| `app_sku` | `appSku` | `S1` |
| `health_path` | `healthPath` | `/health` |
| `availability_threshold` | `availabilityThreshold` | `99` |
| `enable_monitoring` | `enableMonitoring` | `true` |
| `log_retention_days` | `logRetentionDays` | `30` |

Disabling monitoring removes the workspace, Application Insights, external availability test, alert, action group and diagnostic setting from the desired configuration. The app's internal health probe stays enabled. Bicep incremental deployment leaves previously deployed optional resources in place. Terraform state can plan their removal. Review the plan for existing deployments. App Service compute and external monitoring incur charges.

Offline tests cover monitoring enabled and disabled, probe paths, runtime, endpoint selection, certificate checks, metric thresholds and email routing. Verify the actual app response, TLS and alert delivery in the authorized target environment. [Architecture notes](ARCHITECTURE.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 4 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The workload runs on App Service with the original operating system, runtime and per-site settings. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py reliability/health-endpoint-monitoring/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.71 | $82.49 | $989.88 |
| Including example usage | $3.17 | $96.29 | $1,155.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
