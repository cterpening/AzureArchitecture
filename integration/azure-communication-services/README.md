# Azure Communication Services

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Pattern #194 — Multi-channel communications (SMS, email, voice, chat) with Azure Communication Services.

## Overview

Azure Communication Services provides programmable communication capabilities that can be embedded in any application. This pattern deploys an ACS resource for SMS, email, and chat APIs.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ACS Instance | `Microsoft.Communication/communicationServices` | Comms platform |

## References

- [Azure Communication Services overview](https://learn.microsoft.com/en-us/azure/communication-services/overview)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/azure-communication-services/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/communication/communication-service 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/communication/communication-service/0.6.0/avm/res/communication/communication-service).

## AVM compatibility

**Terraform.** The reviewed Terraform registry has no published workload module for Microsoft.Communication/communicationServices. The published Email Communication Service module targets a separate service.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
