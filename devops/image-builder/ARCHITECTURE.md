# Architecture — Azure Image Builder

## Pattern #163

## Overview
Azure Image Builder is a managed Packer-based service that creates custom VM images from base marketplace images, applies customisations (shell, PowerShell, file copy), and distributes the result to Shared Image Gallery or managed disks.

## Component Diagram
```
┌──────────────────────────────────────────────────────┐
│  Resource Group                                      │
│                                                      │
│  [ User-Assigned Identity ] ──► Contributor RG       │
│                                                      │
│  [ Image Builder Template ]                          │
│      source: Ubuntu 22.04 LTS Gen2                   │
│      customize: Shell (update + upgrade)             │
│          │                                           │
│          │ build                                     │
│          ▼                                           │
│  [ Shared Image Gallery ]                            │
│      └─ ubuntu-22-04-lts (hardened)                  │
│            └─ Version 1.0.x                          │
└──────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **User-assigned identity** enables AIB to write to SIG and pull base images
- **SIG distribution** provides versioning and regional replication
- **Incremental ARM deployment** used because `azurerm_image_builder_template` is not in 3.x provider

## Security Controls
- Identity scoped to Contributor on the resource group only
- Images hardened with OS updates before distribution
- SIG versioning enables rollback to previous known-good images

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
