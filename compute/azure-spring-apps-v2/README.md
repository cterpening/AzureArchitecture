# Azure Spring Apps Standard (v2) — Java Microservices Platform

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Azure Spring Apps is in retirement. Basic and Standard closed to new customers on March 17, 2025. Existing estates should plan migration before March 31, 2028. For a new application, evaluate Azure Container Apps or AKS and review Spring-specific dependencies. [Microsoft retirement and migration guidance](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/retirement-announcement)

## Overview
Azure Spring Apps Standard (v2) is a fully managed service for running Spring Boot, Polyglot, and other Java-based microservices without managing Kubernetes or application servers. This pattern deploys a Spring Apps service with a Java 17 application, Key Vault integration, and Log Analytics.

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│  Azure Spring Apps Service (asa-spring-<env>)                  │
│  SKU: Standard (S0)                                            │
│                                                                │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │  App: api-service                                        │  │
│  │  Identity: SystemAssigned                                │  │
│  │  Public: true  |  HTTPS only                             │  │
│  │                                                          │  │
│  │  Deployment: default                                     │  │
│  │    Runtime: Java 17                                      │  │
│  │    JVM opts: -Xmx512m                                    │  │
│  │    CPU: 500m  |  Memory: 1Gi                             │  │
│  │    Instances: 2                                          │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────┘

Key Vault (kv-spring-<env>)          Log Analytics (law-spring-<env>)
  RBAC: Key Vault Secrets User          Spring Apps diagnostic logs
  (app system-assigned identity)
```

## Components

| Resource | Purpose |
|---|---|
| Spring Apps Service (S0) | Managed Spring Boot runtime environment |
| Spring App: api-service | Application definition with system identity |
| Spring App Deployment: default | Active deployment (Java 17, 2 instances) |
| Key Vault (RBAC) | Secrets accessed via managed identity |
| Log Analytics Workspace | Application and platform diagnostic logs |

## CAF Naming
- Spring Apps Service: `asa-spring-<env>`
- Key Vault: `kv-spring-<env>`
- Log Analytics: `law-spring-<env>`

## Deployment

### Terraform
```bash
cd compute/azure-spring-apps-v2/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-spring-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Deploy Spring Boot Application
```bash
az spring app deploy \
  --resource-group rg-spring-prod \
  --service asa-spring-prod \
  --name api-service \
  --artifact-path ./target/api-service.jar \
  --runtime-version Java_17
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | spring-apps |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-APP-004 |
| DataClassification | Internal |

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.AppPlatform/Spring.

**Terraform.** The original deploys Microsoft.AppPlatform/Spring. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.92 | $423.40 | $5,080.80 |
| Including example usage | $14.37 | $437.23 | $5,246.76 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
