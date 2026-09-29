# Architecture — Azure Batch

## Pattern
Managed HPC and parallel compute platform for large-scale job processing.

## Key Design Decisions

1. **BatchService pool allocation** — managed by Azure Batch service
2. **System identity** — for secure storage and Key Vault access
3. **Auto Storage** — linked storage for task inputs/outputs
4. **Pool types**: Dedicated (predictable) vs Spot (cost-optimized)
5. **Task scheduling**: FIFO, fair share, or custom
