# Workflow demand examples

[workflow_demand.scenarios()](workflow_demand.py) returns 18 quantities for seven deployments.
Use these examples to plan measurements. Actual traffic, shared capacity and entitlements remain unknown.

## Event Hubs payloads

Each example assumes a steady rate **across the whole hub**, with 1,024 bytes per event.
Multiply the rate by the duration in seconds and divide by 1,048,576 to get GiB.
Ingress covers 30 days. Retained payload is the amount present once the retention window is full.
The two columns overlap. Values below are rounded to six decimals.

| Deployment | Partitions | Retention | Events/s | Ingress GiB in 30 days | Retained GiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Mainframe CDC](../../data/event-hubs-kafka/mainframe-cdc/terraform/hub.tf) | 1 | 168 hours | 1 | 2.471924 | 0.576782 |
| Mainframe CDC | 1 | 168 hours | 100 | 247.192383 | 57.678223 |
| [Firewall export](../../security/zero-trust-network-firewall/tic-export/terraform/main.tf) | 2 | 48 hours | 1 | 2.471924 | 0.164795 |
| Firewall export | 2 | 48 hours | 100 | 247.192383 | 16.479492 |

Confirm actual event sizes, batching, peak rates, compression, replay and spare namespace capacity.
For firewall logs, measure events reaching the hub separately from individual firewall records.

## Successful deliveries and journal growth

- The [IBM MQ workflow](../../integration/logic-apps-standard/ibm-mq/workflow/mq-inbox/workflow.json)
  browses one message, writes and reads its receipt, posts a notification and acknowledges the message.
  At 1,000 or 100,000 successful messages per month, that gives **5,000 or 500,000 HTTP calls**.
  The sequential one-second trigger also polls an empty queue. Measure those calls, retries and
  collisions separately, then check the existing Standard plan and MQ license.
- The [edge](../../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge/main.tf) and
  [connected](../../hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/connected/main.tf)
  recipes bind existing journals. At 1,000 distinct changes per hour, the
  [dispatch implementation](../../hybrid/arc-enabled-kubernetes/adaptive-apps/dispatch.py)
  gives the following payload sizes for the sample order.

| Component | Bytes per change | 1 hour | 24 hours |
| --- | ---: | ---: | ---: |
| Edge pending JSON with no acknowledgements | 140 | 140,000 bytes | 3,360,000 bytes |
| Connected digest for each accepted event | 64 | 64,000 bytes | 1,536,000 bytes |

The compact JSON uses two UUIDs, order `ORDER-0001` and status `scheduled`. The digest uses hexadecimal
text. Both sites also keep keys and order heads. Edge digests, persistence, replication and memory
overhead are outside the table. Measure actual event shapes and acknowledgement delays.

## Diagnostics and product coverage

- [Four security groups](../../networking/network-security-module/terraform/rules.tf) exist in both cases.
  With no workspace, the [diagnostic settings](../../networking/network-security-module/terraform/main.tf)
  export zero categories. Supplying a workspace enables two categories per group, or **8 group and
  category pairs**. Measure the combined billable volume and confirm retention.
- The [Defender XDR mapping](../../security/microsoft-defender-for-cloud/xdr/products.json) contains
  11 names across **5 product families**. Compare one onboarded family with all five. Count aliases
  once and verify product entitlements, incident overlap and ingestion separately.

Run the [source checks](test_workflow_demand.py) in the [public test environment](AUTOMATION.md#reproduce-a-run).

```sh
python -m unittest discover -s scripts/cost-estimates -p test_workflow_demand.py
```
