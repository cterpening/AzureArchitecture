# Architecture — Azure Static Web Apps (Hybrid Rendering)

## Pattern #142

## Overview
Static Web Apps in Standard SKU supports hybrid rendering: static assets are served from global CDN edge nodes, while SSR routes are handled by integrated Azure Functions. This removes the need for separate App Service hosting for dynamic pages.

## Component Diagram
```
┌────────────────────────────────────────────────────┐
│  Resource Group                                     │
│                                                     │
│  ┌───────────────────────────────────┐              │
│  │  Static Web Apps (Standard)       │              │
│  │  - Staging environments enabled   │              │
│  │  - Hybrid rendering (SSR)         │              │
│  │  - Global CDN edge distribution   │              │
│  └────────────────────────────────── ┘              │
│                                                     │
│  ┌───────────────────────────────────┐              │
│  │  Log Analytics Workspace          │              │
│  └───────────────────────────────────┘              │
└────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Standard SKU** required for private endpoints, SSR, and enterprise CDN
- **Hybrid rendering** enables Next.js / Nuxt SSR without App Service
- **Staging environments** allow preview deployments per branch

## Security Controls
- API key used only for deployment pipelines, not public access
- Custom domains with managed TLS certificates

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
