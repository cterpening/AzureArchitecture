# Architecture Decision Record — Azure Machine Learning Batch Inference

## Status
Implemented

## Context

Batch inference (offline scoring) addresses a different workload pattern from real-time endpoints: large volumes of data are processed asynchronously, results are written to storage, and compute is only needed during job execution. AML batch endpoints are the recommended GA mechanism for this pattern in SDK v2.

## Architecture Decisions

### 1. Compute Cluster Scale-to-Zero
`min_node_count = 0` is set deliberately so the cluster incurs no compute cost when idle. Jobs queue until a node is provisioned. For latency-sensitive batches, increase `min_node_count` to keep warm nodes.

### 2. ADLS Gen2 (HNS enabled) for I/O
HNS (Hierarchical Namespace) is enabled on the storage account to support efficient directory operations on large datasets. The three containers (`batch-inputs`, `batch-outputs`, `models`) provide clear separation of concerns.

### 3. ACR `admin_enabled = false`
The AML workspace uses its SystemAssigned identity with the `AcrPull` role to pull model images. Admin credentials are disabled per security best practice.

### 4. SDK v2 Only
This pattern targets the AML SDK v2 (`azure-ai-ml`) exclusively. Batch v1 pipelines (`azureml.pipeline.steps.PythonScriptStep`) are in maintenance mode.

### 5. Dedicated vs. LowPriority
Default is `Dedicated` priority. For cost-insensitive batch workloads with flexible SLA, consider `LowPriority` (spot) nodes — typically 60–80% cheaper at the cost of potential preemption.

## Deviations from Reference Architecture
- Batch endpoint resource not provisioned via Terraform (AML batch endpoints require the workspace to exist first and are typically created via SDK/CLI post-deployment)
- Private endpoint not included for simplified dev deployment

## Per-entity order forecasts

The optional [training and scoring workflow](examples/order-forecast/README.md) gives the compute identity read access to source orders and write access to a separate results container. Two credential-free Azure ML datastores expose those paths. Named training outputs can be registered as individual entity models or scored through the versioned family model.
