# Azure Digital Twins

Pattern #227 — Azure Digital Twins instance for IoT/environment modeling with Event Hubs telemetry routing.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_digital_twins_instance` | ADT instance |
| `azurerm_eventhub_namespace` | Event routing target |
| `azurerm_eventhub` | Telemetry events hub |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/azure-digital-twins/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/digital-twins/digital-twins-instance 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/digital-twins/digital-twins-instance/0.5.0/avm/res/digital-twins/digital-twins-instance).
