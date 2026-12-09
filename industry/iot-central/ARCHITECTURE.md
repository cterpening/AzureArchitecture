# Architecture: Azure IoT Central

Existing applications only. Azure closed new IoT Central application creation on September 23, 2026. Existing applications can run through September 20, 2029. For a new solution, plan for IoT Hub device connectivity and provisioning, and select analytics and visualization separately. [Microsoft transition guide](https://learn.microsoft.com/en-us/azure/iot-central/core/iot-central-evolution)

## Design Decisions

### SaaS vs IaaS IoT
IoT Central is a fully managed SaaS IoT platform — no IoT Hub, DPS, Stream Analytics, or custom dashboards to manage. This existing-estate design manages device fleets and exports telemetry without operating those infrastructure components separately.

### ST1 SKU
ST1 provides unlimited devices and 5,000 messages/month included. ST0 is free but limited to 2 devices and 400 messages (dev/test only). ST2 provides 30,000 messages/month for higher volume.

## IoT Central Architecture

```
IoT Devices (MQTT/HTTPS)
   │  DPS + SAS Token / X.509
   ▼
Azure IoT Central (iotc-iotcentral-dev)
   ├─ Device Registry
   ├─ Device Templates (PnP models)
   ├─ Telemetry storage (short-term)
   ├─ Rules Engine → Email / Webhook actions
   ├─ Dashboards
   └─ Data Export
       ├─ Event Hubs → Stream Analytics → Power BI
       ├─ Service Bus → backend processing
       └─ Blob Storage → cold analytics
```

## Security Architecture

| Control | Implementation |
|---|---|
| Device auth | SAS tokens or X.509 certificates via DPS |
| User auth | Azure AD (B2C for external users) |
| Data export | System-assigned identity (no keys) |
| Network | HTTPS/MQTT TLS 1.2+ |
| RBAC | Administrator / Builder / Operator roles |
| CAF tagging | All 6 mandatory tags applied |
