# Azure Policy + Defender for Cloud — Security Posture Management

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Overview
Microsoft Defender for Cloud (formerly Azure Security Center) combined with Azure Policy provides continuous security posture management, workload protection, and policy compliance enforcement across Azure subscriptions.

## Architecture

```
Azure Subscription
│
├─ Defender for Cloud Plans (Standard tier)
│   ├─ VirtualMachines → agent-based threat protection
│   ├─ SqlServers → Advanced Threat Protection
│   ├─ StorageAccounts → malware scanning, anomaly detection
│   ├─ Containers → Defender for Containers (AKS, ACR)
│   ├─ KeyVaults → access anomaly detection
│   └─ Arm → ARM-layer attack detection
│
├─ Security Center Workspace
│   └─ Log Analytics (law-dfc-<env>-security)
│       └─ 90-day retention, security events
│
├─ Azure Policy Assignments
│   ├─ Azure Security Benchmark initiative
│   └─ Require "Environment" tag on resource groups
│
└─ Security Contact: security-team@example.com
    └─ Alert notifications + admins alerts: enabled
```

## Components

| Resource | Purpose |
|---|---|
| Defender for Cloud (6 plans) | Threat protection across workload types |
| Security Center Workspace | Log Analytics backing store for security events |
| Security Center Contact | Alert recipient for threat notifications |
| Policy: Azure Security Benchmark | 200+ controls for CIS/NIST compliance |
| Policy: Require Environment tag | Tag governance on resource groups |
| Log Analytics Workspace | 90-day security log retention |

## CAF Naming
- Resource Group: `rg-dfc-<env>`
- Log Analytics: `law-dfc-<env>-security`

## Deployment

### Terraform (subscription-level resources)

The native starter requires Terraform 1.11.0 or later and pins AzureRM 5.16.0. Set `ARM_SUBSCRIPTION_ID` to the intended subscription. The security contact uses `default1`, the name AzureRM 3.117.1 supplied when it was omitted. [Previous provider default](https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/internal/services/securitycenter/security_center_contact_resource.go#L38-L44) · [Current contact schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/security_center_contact.html.markdown)

For an existing installation, save the state and dependency lock file, inspect `terraform state show azurerm_security_center_contact.contact` in the native Terraform folder, and match the configured name to the last segment of the deployed contact ID. Renaming the contact forces replacement. Run `terraform init -upgrade` and review a refreshed plan for the same subscription, contact, recipient and notification flags, and the same six Standard plans and two policy assignments. [Provider upgrade guide](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```bash
cd security/defender-for-cloud/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep (subscription-scope)

Run this example from the starter folder containing this README.
```bash
az deployment sub create \
  --location eastus2 \
  --template-file bicep/main.bicep \
  --parameters environment=prod owner=security-team@example.com
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | defender-cloud |
| ManagedBy | Terraform / Bicep |
| Owner | security-team@example.com |
| CostCenter | CC-SEC-001 |
| DataClassification | Internal |

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.Security/pricings, Microsoft.Security/securityContacts.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Security/pricings, Microsoft.Security/securityContacts.

## Pilot workload benchmark

Observe seven benchmark controls for a Linux VM and its storage account, then evaluate the Azure Policy results against the workload inventory. [Deploy and collect evidence](workload-benchmark/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
