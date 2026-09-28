# Architecture — Pattern #104: Azure Load Testing

## Design

This pattern deploys a managed load testing plane on Azure. Test scripts (JMeter `.jmx` files) are stored in blob storage and referenced when creating test runs. The Load Testing service orchestrates distributed test engines and streams results back for analysis.

## Component Diagram

```
┌──────────────────────────────────────────────────────┐
│  Resource Group                                       │
│                                                       │
│  ┌────────────────────────┐   ┌──────────────────┐   │
│  │  Azure Load Testing    │   │  Storage Account │   │
│  │  (SystemAssigned MSI)  │   │  ┌─────────────┐ │   │
│  │                        │   │  │test-scripts │ │   │
│  │  Test Runs             │──►│  │  (container)│ │   │
│  │  Metrics & Reports     │   │  └─────────────┘ │   │
│  └──────────┬─────────────┘   └──────────────────┘   │
│             │                                         │
│  ┌──────────▼─────────────┐                          │
│  │  Log Analytics         │                          │
│  │  Workspace             │                          │
│  └────────────────────────┘                          │
└──────────────────────────────────────────────────────┘

  Deployer ──► Load Test Contributor (on load test resource)
```

## Security Model

| Concern | Control |
|---|---|
| Identity | System-assigned MSI on load test service |
| Storage access | Private container, no public blob access |
| Test management | Load Test Contributor scoped to the load test resource |
| Transport | TLS 1.2 minimum on storage account |

## Key Design Decisions

- **JMX scripts in blob storage**: Decouples test artifacts from infrastructure code; scripts are uploaded separately and referenced by URL in test configurations.
- **Standard LRS storage**: Cost-efficient for ephemeral test artifacts; upgrade to GRS for cross-region durability if needed.
- **SystemAssigned identity**: The load test service can be granted access to application resources (e.g., Key Vault secrets) without credential management.
