# Architecture — Azure Stream Analytics + Power BI Real-Time Dashboard

## Design Decisions

- **Compatibility level 1.2** — latest ASA SQL features and performance improvements
- **Tumbling window (30s)** — non-overlapping time slices for telemetry aggregation
- **Blob output** — for durable archival; Power BI output requires OAuth and portal-only setup
- **Dedicated consumer group** for ASA — never share `$Default` in production

## Data Flow

```
IoT Devices / Event Producers
         │
         ▼ AMQP/HTTPS
Event Hub (asa-input, 4 partitions)
         │ asa-consumer group
         ▼
Stream Analytics Job (3 SU)
  │  30-second Tumbling Window
  │  GROUP BY deviceId
  ├─ BlobOutput → Storage (JSON, partitioned by date/time)
  └─ [Power BI Output — configure in portal]
                │
                ▼
        Power BI Streaming Dataset → Dashboard
```

## Windowing Functions

| Window | Use Case |
|---|---|
| TumblingWindow | Non-overlapping fixed time slices |
| HoppingWindow | Overlapping time slices |
| SlidingWindow | Triggers when event arrives |
| SessionWindow | Groups by activity gaps |

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
