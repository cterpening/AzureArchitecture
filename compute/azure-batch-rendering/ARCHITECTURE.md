# Architecture Notes: Azure Batch HPC Rendering Farm

## Batch Account Naming Constraint

Batch account names must be globally unique, 3–24 lowercase alphanumeric characters. This pattern uses `batch${projectName}${suffix}` — with `projectName` limited to 10 characters and `suffix` at 6 characters, the total is `4 + 10 + 6 = 20` characters — safely within the 24-char limit.

## Pool Design: Dedicated vs Low-Priority

```
render-pool (dedicated):
  target_dedicated_nodes = 2      ← always warm, never evicted
  target_low_priority_nodes = 0

render-spot-pool (low-priority):
  target_dedicated_nodes = 0
  target_low_priority_nodes = 10  ← can be evicted mid-task by Azure
```

**Eviction behaviour**: When a low-priority node is evicted, the running task is interrupted and re-queued. Configure `max_task_retry_count` on each task to handle this. For rendering, each frame is idempotent — eviction simply re-renders that frame on another node.

## Auto-Scale Formula

For demand-driven cost savings, replace `fixed_scale` with `auto_scale`:

```
// Scale up based on pending task count
$samples = $ActiveTasks.GetSample(TimeInterval_Minute * 5);
$pendingTasks = max(0, avg($samples));
$nodesToAdd = $pendingTasks / 4;  // 4 tasks per node
$TargetLowPriorityNodes = min(max($nodesToAdd, 0), 50);
$NodeDeallocationOption = taskcompletion;
```

This scales to zero when no tasks are pending — eliminating idle VM cost entirely.

## Storage Integration

Batch auto-storage (linked storage account) provides:
- Automatic task resource file staging from blob containers
- Output file upload from task stdout/stderr
- Application package storage

For large input datasets (scene files, textures), mount Azure Files for shared access:
```hcl
azure_file_share {
  account_name = azurerm_storage_account.main.name
  account_key  = azurerm_storage_account.main.primary_access_key
  azure_file_url = "https://<storage>.file.core.windows.net/scenes"
  mount_options  = "-o vers=3.0"
  relative_mount_path = "scenes"
}
```

## Start Task: Software Installation

The start task runs once when a node joins the pool. For faster pool scale-up in production:
1. Pre-bake a custom VM image with all rendering software installed (use Azure Image Builder)
2. Reference the custom image in `storage_image_reference` (use `id` instead of `publisher/offer/sku`)
3. Remove the apt-get start task entirely — node is ready immediately after provisioning

## Checkpoint Pattern for Long Renders

For multi-hour renders, implement frame-level checkpointing:
```python
# Task command: render frame, then mark complete
command = f"blender -b scene.blend -f {frame} -o /mnt/outputs/frame####.png && echo DONE > /mnt/outputs/frame{frame:04d}.done"
```

The orchestrator checks for `.done` marker files before submitting duplicate tasks.

## References

- [Azure Batch documentation](https://learn.microsoft.com/en-us/azure/batch/)
- [HPC CGI rendering example](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/hpc-cgi-rendering)
- [Auto-scale formulas](https://learn.microsoft.com/en-us/azure/batch/batch-automatic-scaling)
- [Azure Batch Explorer (GUI)](https://azure.github.io/BatchExplorer/)
