# Azure Load Testing

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Pattern #222 — Azure Load Testing service for performance and scalability validation.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_load_test` | Azure Load Testing resource |

The optional [Event Hubs JMeter sampler](examples/event-hubs/README.md) sends device readings with the engine’s system-assigned identity. Terraform and Bicep grant sender access on a single existing event hub. The example includes a Java plugin, a JMX plan, a deployable Azure Load Testing bundle and a loopback integration test.

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-load-testing-new/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/load-test-service/load-test 0.4.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/load-test-service/load-test/0.4.4/avm/res/load-test-service/load-test).

## AVM compatibility

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.LoadTestService/loadTests.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.95 | $28.80 | $345.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
