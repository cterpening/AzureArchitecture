# Cost estimate for `networking/network-security-module`

**Blocked · No priced rows · eastus**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

Identify which of the four subnets send diagnostics or existing flow logs. Estimate log GB and retention by destination, then check any shared DDoS protection plan and billable network paths.

## What to confirm

- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
