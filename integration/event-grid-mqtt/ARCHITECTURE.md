# Architecture Decision Record — Azure Event Grid MQTT Namespace

## Status
Accepted

## Context
IoT workloads require a scalable MQTT broker that integrates natively with Azure event streaming. Event Grid MQTT Namespace replaces Azure IoT Hub MQTT endpoints with a more flexible, standards-compliant broker.

## Decision
Deploy Event Grid MQTT Namespace with topic spaces for device telemetry publishing and cloud-to-device command subscription. Route events to Event Hubs for downstream stream processing.

## Key Design Decisions

### 1. Topic Space Design
Two topic spaces enforce separation of concerns:
- **Publish** (`devices/+/telemetry/#`): devices can only publish to their own telemetry topic
- **Subscribe** (`devices/+/commands/#`): devices can only subscribe to their own command topic

### 2. Client Groups with Attribute Filtering
Client group query (`attributes.type IN ['sensor', 'gateway', 'actuator']`) restricts membership to known device types, reducing blast radius if a client is compromised.

### 3. SystemAssigned Identity
The namespace identity enables routing to Event Hubs without key-based credentials.

### 4. ARM Template for Terraform
`azurerm_eventgrid_namespace` resources are not available in the azurerm 3.x provider. An `azurerm_resource_group_template_deployment` wraps the ARM API directly.

## Consequences
- **Positive**: Standards-compliant MQTT v5.0 with native Azure routing
- **Positive**: Topic template wildcards allow per-device namespace isolation
- **Negative**: Client certificate management required for production (TLS mutual auth)
- **Trade-off**: ARM deployment resource in Terraform reduces plan fidelity vs. native resources

## References
- [Event Grid MQTT overview](https://learn.microsoft.com/azure/event-grid/mqtt-overview)
- [Topic spaces](https://learn.microsoft.com/azure/event-grid/mqtt-topic-spaces)
- [Client authentication](https://learn.microsoft.com/azure/event-grid/mqtt-client-authentication)
