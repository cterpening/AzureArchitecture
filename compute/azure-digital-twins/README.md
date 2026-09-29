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
