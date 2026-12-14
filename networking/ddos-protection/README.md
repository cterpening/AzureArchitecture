# Azure DDoS Protection Standard

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Enterprise DDoS protection for Azure-hosted workloads using Azure DDoS Protection Standard plan. Protects all public IPs in the VNet, with flow log diagnostics, mitigation reports, and metric-based alerts sent to an action group.

## Source

[Azure DDoS Protection overview](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview)

## Category

`networking`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **DDoS Protection Plan** — shared plan covering all VNets attached to it
- **Protected VNet** — web and app subnets, DDoS plan enabled
- **Standard Public IP** — protected by DDoS plan, diagnostics enabled
- **Metric Alert** — triggers on `IfUnderDDoSAttack > 0` with email notification
- **Log Analytics** — DDoS flow logs, mitigation reports, notifications

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_network_ddos_protection_plan` | DDoS plan (covers all attached VNets) |
| `azurerm_virtual_network` | Protected VNet with plan attached |
| `azurerm_public_ip` | Standard SKU public IP (DDoS protected) |
| `azurerm_monitor_metric_alert` | Attack detection alert |
| `azurerm_monitor_action_group` | Email notification on attack |
| `azurerm_log_analytics_workspace` | Diagnostics and flow logs |

## Prerequisites

- Azure subscription (DDoS Protection Standard has a fixed monthly cost)
- Terraform >= 1.3.0, AzureRM provider 5.16.0

## Usage

```bash
cd networking/ddos-protection/terraform
terraform init
terraform apply -var="project_name=myproj" -var="alert_email=ops@mycompany.com"
```

## DDoS Tiers

| Tier | Protection | Cost |
|---|---|---|
| Basic (free) | Infrastructure-level only | Free |
| **Standard** | Per-IP, adaptive tuning, telemetry, SLA | ~$2,944/month |

## Customization

- Attach additional VNets to the same DDoS plan for cost sharing
- Add more public IPs to the protected VNet
- Integrate with Microsoft Sentinel for advanced threat correlation

## Operational Considerations

- DDoS plan is regional — one plan per region
- Attack mitigation begins automatically within 2 minutes of attack detection
- Flow logs are streamed to Log Analytics in real-time

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $96.89 | $2,947.20 | $35,366.38 |
| Including example usage | $97.35 | $2,961.00 | $35,531.98 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Standard plan: ~$2,944/month fixed + per-resource fees
- Cost sharing: one plan covers multiple VNets — spread cost across workloads
- Consider DDoS IP Protection for smaller deployments

## Security Considerations

- Standard Public IPs are required — Basic IPs do not get DDoS protection
- Enable diagnostic logs for post-attack forensics
- Combine with Azure Firewall and WAF for layered defense

## Known Gaps

- DDoS Rapid Response (DRR) team engagement not automated
- Cost sharing across VNets not configured in this baseline

## Next Steps

- Attach additional protected VNets to the same plan
- Configure DDoS telemetry dashboards in Azure Monitor Workbooks
- Integrate alerts with PagerDuty/ServiceNow via webhook

## Terraform with Azure Verified Modules

After initialization, run the repository-level `python scripts/avm_terraform_plans.py networking/ddos-protection/AVM_Terraform` command to inspect properties inside the published module.

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-ddosprotectionplan 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-ddosprotectionplan/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/ddos-protection/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/ddos-protection-plan 0.3.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/ddos-protection-plan/0.3.2/avm/res/network/ddos-protection-plan).
