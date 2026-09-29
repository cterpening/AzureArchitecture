# Architecture — Azure IoT Hub Device Provisioning Service

## Pattern #157

## Overview
IoT Hub DPS enables zero-touch, just-in-time provisioning of millions of IoT devices to the right IoT Hub, without human intervention. Devices use X.509 certificates or TPM attestation to authenticate during provisioning.

## Component Diagram
```
┌────────────────────────────────────────────────────────┐
│  Resource Group                                        │
│                                                        │
│  Device (X.509 / TPM)                                  │
│        │                                               │
│        │ DPS enrollment + attestation                  │
│        ▼                                               │
│  [ IoT Hub DPS (S1, Hashed allocation) ]               │
│        │ assign + return IoT Hub hostname              │
│        ▼                                               │
│  [ IoT Hub S1 ] ← device connects directly            │
│        │                                               │
│        └─ Telemetry routing → Event Hub / Storage      │
│                                                        │
│  [ Log Analytics Workspace ]                           │
└────────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Hashed allocation** distributes devices evenly across linked hubs
- **DPS decouples** provisioning from connection — devices only know DPS endpoint
- **S1 SKU** supports up to 400,000 daily messages; scale capacity units as needed

## Security Controls
- X.509 certificates or TPM provide hardware-rooted attestation
- Enrollment groups allow bulk certificate management

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
