# Architecture — Azure Lab Services

## Pattern
Managed VM lab environments for education and training with auto-shutdown and quota controls.

## Components

```
┌─────────────────────────────────────────────────┐
│               Lab Plan                          │
│  Auto-shutdown policy                           │
│  Allowed regions                                │
│  Default connection profile                     │
│  ┌───────────────────────────────────────────┐ │
│  │  Lab                                      │ │
│  │  Template VM ──▶ Student VMs (capacity=5) │ │
│  │  Usage quota: 10h / student               │ │
│  └───────────────────────────────────────────┘ │
└─────────────────────────────────────────────────┘
```

## Key Design Decisions

1. **Lab Plan** centralizes policies across multiple labs
2. **Auto-shutdown** on idle saves compute costs
3. **Usage quota** caps per-student hours
4. **Open access disabled** — students invited via email

## Security

- Closed access: only invited users can register
- Lab VMs isolated from production networks
- Auto-shutdown prevents runaway costs
