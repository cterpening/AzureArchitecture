# Azure Load Testing

Pattern #222 — Azure Load Testing service for performance and scalability validation.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_load_test` | Azure Load Testing resource |

The optional [Event Hubs JMeter sampler](examples/event-hubs/README.md) sends device readings with the engine’s system-assigned identity. Terraform and Bicep grant sender access on a single existing event hub. The example includes a Java plugin, a JMX plan, a deployable Azure Load Testing bundle and a loopback integration test.

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
