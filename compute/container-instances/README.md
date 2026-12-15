# Azure Container Instances — Simple Container Workloads

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Overview

Serverless container hosting with **Azure Container Instances (ACI)** — run containers on demand without managing VMs or orchestrators. This pattern covers VNet-injected private containers (for workloads requiring network isolation), ACR integration with user-assigned MSI (no admin credentials), and Log Analytics diagnostics. Includes an init/job container pattern for one-shot tasks.

## Source Reference

- [Azure Container Instances overview](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview)
- [VNet integration for ACI](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-vnet)
- [ACR authentication from ACI](https://learn.microsoft.com/en-us/azure/container-instances/using-azure-container-registry-mi)

## Category

`compute`

## Status

✅ Implemented

## Architecture Overview

```
VNet 10.0.0.0/16
  snet-aci 10.0.1.0/24 (delegated: Microsoft.ContainerInstance/containerGroups)
    │
    ├── Container Group: aci-web (Private IP, restart: OnFailure)
    │     └── Container: web  (ACR image, port 80, user-assigned MSI pull)
    │
    └── Container Group: aci-init (No IP, restart: Never)
          └── Container: init-job  (one-shot, public MCR image)

User-Assigned MSI
  └── AcrPull → Container Registry

Log Analytics ← ACI diagnostic logs
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Container logs |
| `azurerm_virtual_network` + ACI subnet | VNet-injected private networking |
| `azurerm_container_registry` | Private image registry (admin disabled) |
| `azurerm_user_assigned_identity` | MSI for ACI → ACR pull |
| `azurerm_role_assignment` (AcrPull) | Grants MSI pull access to ACR |
| `azurerm_container_group` (web) | VNet-injected web container |
| `azurerm_container_group` (init) | One-shot job container (no IP) |

## Usage

```bash
cd compute/container-instances
terraform -chdir=terraform init
terraform -chdir=terraform apply -var project_name=myaci -var environment=dev
```

Push an image and update the deployment:
```bash
az acr build --registry <acr-name> --image myapp:latest .
terraform -chdir=terraform apply -var container_image=myapp:latest
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `container_image` | `nginx:latest` | Image name within ACR |
| `container_cpu` | `1` | vCPU cores |
| `container_memory_gb` | `1.5` | RAM in GB |

## When to use ACI vs AKS vs Container Apps

| Scenario | Best choice |
|---|---|
| One-shot jobs, CI tasks, init containers | **ACI** |
| Long-running services needing auto-scale | Container Apps |
| Complex microservices, custom networking | AKS |
| Low-traffic APIs, event-driven functions | Azure Functions |

## Security Considerations

- ACR admin disabled; MSI-based pull via `AcrPull` role.
- Container group in VNet subnet — no public IP exposed.
- Use `secureEnvironmentVariables` (not `environmentVariables`) for secrets.
- For production: store secrets in Key Vault and inject via volume mount.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-containerinstance-containergroup 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-containerinstance-containergroup/azurerm/0.3.0). The init container group uses the native provider to preserve its None IP address type. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** All 13 MCR-published avm/res/container-instance/container-group releases from 0.1.0 through 0.7.1 require integer CPU requests. The original uses 0.5 CPU or a configurable decimal CPU allocation. A fractional request fails the registry interface before deployment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.67 | $20.28 | $243.31 |
| Including example usage | $2.25 | $68.56 | $822.70 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
