# Cost estimate for `integration/logic-apps-standard/ibm-mq`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Measure polling frequency, messages, retries and receipt size. Check the existing Logic Apps Standard plan and add Blob writes, verification reads, retention, queue operations and IBM MQ connectivity.

## What to confirm

- Measure storage queue operations and message volume separately from blobs. [`azurerm_storage_queue.ready`](../../terraform/inbox.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
