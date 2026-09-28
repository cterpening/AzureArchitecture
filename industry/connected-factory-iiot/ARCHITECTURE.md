# Architecture — Pattern #100: Connected Factory / Industry 4.0

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-<project>-<suffix>                              │
│                                                                     │
│  Factory Floor (OT Layer)                                           │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  IoT Devices: PLCs, Sensors, SCADA, OPC-UA servers           │   │
│  └───────────────────────────┬──────────────────────────────────┘   │
│                              │ MQTT / AMQP / HTTPS                  │
│                              ▼                                      │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Azure IoT Hub: iot-<project>-<suffix>                        │   │
│  │  S1 (1 unit) | Identity: SystemAssigned                       │   │
│  │                                                               │   │
│  │  Route: DeviceMessages → storage-endpoint                     │   │
│  │  (batch 60s | max 300MB | JSON encoding)                      │   │
│  └──────────────┬──────────────────────────┬──────────────────┘   │
│                 │                          │                        │
│          Telemetry Archive          Event Streaming                 │
│                 ▼                          ▼                        │
│  ┌─────────────────────────┐  ┌─────────────────────────────┐      │
│  │  Storage Account         │  │  Event Hubs Namespace        │      │
│  │  st<project><suffix>     │  │  evhns-<project>-<suffix>    │      │
│  │  Standard LRS | TLS 1.2  │  │  Standard | 1 TU             │      │
│  │                          │  │                             │      │
│  │  iot-data (container)    │  │  iot-events (4 partitions)  │      │
│  └─────────────────────────┘  └─────────────────────────────┘      │
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Azure Digital Twins: dt-<project>-<suffix>                   │   │
│  │  Identity: SystemAssigned                                     │   │
│  │                                                               │   │
│  │  DTDL Models: Factory → Line → Machine → Sensor              │   │
│  │  Twin Graph: Physical topology representation                 │   │
│  └──────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌──────────────────────────────┐                                   │
│  │  Log Analytics Workspace      │◄── Connections, DeviceTelemetry, │
│  │  log-<project>-<suffix>       │    C2DCommands,                  │
│  └──────────────────────────────┘    DeviceIdentityOperations,      │
│                                      AllMetrics                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Roles

### Azure IoT Hub (S1)
- **Device connectivity**: Supports MQTT, AMQP, HTTPS protocols with device SDK or direct protocol
- **Message routing**: All `DeviceMessages` are routed to `storage-endpoint` for cold path archival
- **S1 SKU**: 400,000 messages/day; scale capacity for higher-volume factories
- **System-assigned identity**: For downstream authentication to Event Hubs / Storage

### Storage Account (IoT Archive)
- Raw device messages land here as JSON-encoded blobs
- 60-second batch interval minimises write amplification
- 300 MB chunk size (314,572,800 bytes) — Azure default maximum
- Cold path analytics: query via Azure Data Explorer or Spark

### Azure Digital Twins
- Stores a live digital representation of the factory physical topology
- DTDL models define the schema for Factory → Production Line → Machine → Sensor hierarchy
- **Twin graph** enables spatial queries ("all sensors in Building 3 reporting > 80°C")
- Integrates with Time Series Insights (deprecated) or Azure Data Explorer for time-series analysis

### Event Hubs (Hot Path)
- `iot-events` hub enables real-time stream processing via ASA, Spark Structured Streaming, or Azure Functions
- 4 partitions enable parallel processing by multiple consumer groups
- Typically populated by an IoT Hub Event Grid integration or a Functions bridge

### Diagnostic Logging
| Category | Purpose |
|---|---|
| `Connections` | Device connect/disconnect events for liveness monitoring |
| `DeviceTelemetry` | Message-level telemetry tracking |
| `C2DCommands` | Cloud-to-device command delivery audit |
| `DeviceIdentityOperations` | Device registration create/update/delete |

## Data Flow

```
Device (OPC-UA / MQTT)
        │
        ▼
IoT Hub (device-to-cloud ingestion)
        │
        ├──► Message Routing → Storage Account (iot-data)
        │    JSON blobs for cold analytics
        │
        └──► Event Grid / Functions bridge → Event Hubs (iot-events)
             Hot path for real-time processing (ASA, Databricks)
                    │
                    ▼
             Digital Twins update (live spatial state)
```

## Design Decisions

1. **S1 IoT Hub** chosen over Basic — Basic tier lacks message routing (custom endpoints), cloud-to-device messages, and device twins.
2. **JSON encoding** for storage container: human-readable and queryable without deserialization for ad-hoc analysis.
3. **Digital Twins as spatial layer**: decouples the physical model from telemetry data, enabling model evolution without pipeline changes.
4. **Event Hubs for hot path**: IoT Hub's built-in endpoint is Event Hub-compatible, but a separate namespace provides independent scaling and consumer isolation.
