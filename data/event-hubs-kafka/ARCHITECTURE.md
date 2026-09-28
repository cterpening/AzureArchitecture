# Architecture — Event Hubs Kafka Endpoint

## Design Decisions

- **Standard tier** chosen for Kafka endpoint support (Basic does not support Kafka)
- **Schema Registry** enforces Avro schema with Forward compatibility to allow field additions
- **Capture enabled on telemetry hub** — high-volume stream needs persistent archival; orders hub is lower-volume
- **Consumer groups** isolate analytics and streaming processors so offset tracking is independent

## Kafka Compatibility

Event Hubs exposes a Kafka-compatible endpoint on port 9093 with SASL_SSL. No code changes needed for existing Kafka producers/consumers — just update bootstrap.servers.

```
bootstrap.servers=<namespace>.servicebus.windows.net:9093
security.protocol=SASL_SSL
sasl.mechanism=PLAIN
sasl.jaas.config=org.apache.kafka.common.security.plain.PlainLoginModule required \
  username="$ConnectionString" \
  password="<connection-string>";
```

## Data Flow

```
Kafka Producers
      │
      ▼ port 9093 (SASL_SSL)
Event Hubs Namespace
  ├─ telemetry hub → Capture → Blob Storage (Avro)
  │     └─ analytics-consumer group → Stream Analytics / Databricks
  └─ orders hub
        └─ streaming-consumer group → Azure Functions / Logic Apps
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
