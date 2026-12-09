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
