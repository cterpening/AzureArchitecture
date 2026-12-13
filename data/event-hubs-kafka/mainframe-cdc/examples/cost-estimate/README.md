# Cost estimate for `data/event-hubs-kafka/mainframe-cdc`

**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Measure the initial Db2 load separately from ongoing change events and replay traffic. Check spare namespace throughput and seven-day retention, then add replication tool licensing and receiver compute.

## What to confirm

- Locate the external Event Hubs namespace and reconcile capacity and ingress. [`azurerm_eventhub.changes`](../../terraform/hub.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
