# Azure Batch HPC Rendering Farm

## Overview

High-Performance Computing (HPC) rendering farm using **Azure Batch** — a managed job scheduling service that automatically provisions and manages pools of compute nodes. This pattern covers CPU rendering (Blender) with dedicated nodes and low-priority (spot) nodes for cost-optimised burst capacity.

## Source Reference

- [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview)
- [HPC rendering on Azure](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/hpc-cgi-rendering)
- [Azure Batch pricing](https://azure.microsoft.com/en-us/pricing/details/batch/)

## Category

`compute`

## Status

✅ Implemented

## Architecture Overview

```
Job submission (REST API / SDK / Azure Batch Explorer)
        │
        ▼
Azure Batch Account
  ├── render-pool (dedicated nodes — Standard_D4s_v3)
  │     start task: apt install blender
  │     node agent: batch.node.ubuntu 22.04
  │
  └── render-spot-pool (low-priority — up to 10 nodes)
        start task: apt install blender
        (may be evicted — use for fault-tolerant frames)

Storage Account
  ├── inputs/   ← scene files, assets
  └── outputs/  ← rendered frames
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Batch service logs |
| `azurerm_storage_account` | Input/output blob storage (auto-linked to Batch) |
| `azurerm_key_vault` | Batch account key storage |
| `azurerm_batch_account` | Batch management endpoint |
| `azurerm_batch_pool` (render) | Dedicated render nodes |
| `azurerm_batch_pool` (spot) | Low-priority burst nodes |
| `azurerm_monitor_diagnostic_setting` | ServiceLog → Log Analytics |

## Usage

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

### Submit a rendering job (Python SDK)

```python
from azure.batch import BatchServiceClient
from azure.batch.models import *
from azure.identity import DefaultAzureCredential

client = BatchServiceClient(
    DefaultAzureCredential(),
    batch_url=f"https://{batch_account_name}.{location}.batch.azure.com"
)

# Create job
client.job.add(JobAddParameter(
    id="render-job-001",
    pool_info=PoolInformation(pool_id="render-pool")
))

# Add frame tasks
for frame in range(1, 251):
    client.task.add("render-job-001", TaskAddParameter(
        id=f"frame-{frame:04d}",
        command_line=f"/bin/bash -c 'blender -b /mnt/inputs/scene.blend -f {frame} -o /mnt/outputs/frame####.png'"
    ))
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max **10 chars** |
| `render_vm_size` | `Standard_D4s_v3` | CPU; use `Standard_NV6` for GPU |
| `render_node_count` | `2` | Dedicated always-on nodes |
| `spot_pool_max_nodes` | `10` | Max low-priority burst nodes |

> **Note**: `project_name` max is 10 (not 12) — Batch account name = `batch` + name + 6-char suffix = max 24 chars.

## GPU Rendering

For GPU-accelerated rendering (NVIDIA GPU + CUDA/OptiX):
- Use `Standard_NV6` (1× M60 GPU) or `Standard_NC6s_v3` (1× V100)
- Install CUDA drivers in `start_task`
- Enable GPU renderer in Blender: `blender -b scene.blend --python-expr "import bpy; bpy.context.preferences.addons['cycles'].preferences.compute_device_type='CUDA'"`

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $9.22 | $280.32 | $3,363.84 |
| Including example usage | $9.68 | $294.38 | $3,532.61 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Pool | Hourly per node | Cost model |
|---|---|---|
| Dedicated `Standard_D4s_v3` | ~$0.19 | Always-on (pay even when idle) |
| Low-priority `Standard_D4s_v3` | ~$0.04 | Up to 80% cheaper; may be evicted |

Set `target_dedicated_nodes = 0` between render jobs to stop billing. Use auto-scale formula for demand-based scaling.

## Security Considerations

- Batch account uses `StorageKeys` auth mode (simplest). For production, switch to `BatchAccountManagedIdentity` and grant the Batch account MSI `Storage Blob Data Contributor`.
- Render nodes don't need public IPs — deploy pool in a VNet subnet for full network isolation.
- Use `azurerm_batch_pool.network_configuration` to attach the pool to a VNet subnet.

## Next Steps

1. Set `target_dedicated_nodes = 0` when not rendering and add an auto-scale formula.
2. Mount Azure Files share on render nodes for scene file access.
3. Add GPU pool with NVIDIA driver start task for hardware-accelerated rendering.
4. Integrate Azure Batch Explorer for visual job monitoring.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-batch-batchaccount 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-batch-batchaccount/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/azure-batch-rendering/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/batch/batch-account 0.12.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/batch/batch-account/0.12.1/avm/res/batch/batch-account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
