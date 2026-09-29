# Architecture — Azure AI Foundry

## Overview

Azure AI Foundry (formerly Azure AI Studio) is the enterprise platform for building, evaluating, and deploying AI applications. It introduces a Hub/Project model: the Hub is a shared organizational unit containing connections (AI services, storage, Key Vault), and Projects are collaborative workspaces where teams build agents, fine-tune models, and run experiments.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-ai-foundry-dev                              │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │  AI Foundry Hub: mlw-hub-ai-foundry-dev                 │   │
│  │  kind = "Hub" | MSI: SystemAssigned                     │   │
│  │                                                         │   │
│  │  Connections:                                           │   │
│  │  ┌──────────────────┐  ┌──────────────────────────┐    │   │
│  │  │  Storage Account │  │  Azure OpenAI / AI Svc   │    │   │
│  │  └──────────────────┘  └──────────────────────────┘    │   │
│  │                                                         │   │
│  │  ┌─────────────────────────────────────────────────┐   │   │
│  │  │  AI Project: mlw-proj-ai-foundry-dev            │   │   │
│  │  │  kind = "Project"                               │   │   │
│  │  │  - Model catalog deployments                    │   │   │
│  │  │  - Prompt flow / Agents                         │   │   │
│  │  │  - Evaluation pipelines                         │   │   │
│  │  └─────────────────────────────────────────────────┘   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  Supporting Resources:                                          │
│  Storage Account | Key Vault | Application Insights             │
└─────────────────────────────────────────────────────────────────┘
```

## Components

### AI Foundry Hub
- Organizational container for shared infrastructure
- Manages connections to AI services, storage, compute, and secrets
- Provides RBAC boundary for the organization

### AI Foundry Project
- Team-level workspace nested under the Hub
- Inherits Hub connections automatically
- Supports: model deployments, prompt flows, Agents SDK, evaluations

### Supporting Resources
- **Storage Account** — artifacts, datasets, evaluation results
- **Key Vault** — API keys, model access tokens
- **Application Insights** — tracing, logging, performance metrics

## AI Development Workflow

```
1. Create Hub  →  2. Create Project  →  3. Add AI connections
        ↓
4. Deploy models from catalog (GPT-4, Llama, Mistral, ...)
        ↓
5. Build agents / prompt flows  →  6. Evaluate  →  7. Deploy
```

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI on Hub + Project |
| Secrets | Key Vault integration |
| Monitoring | Application Insights telemetry |
| Network | Private endpoints (optional, extend pattern) |
| RBAC | Azure RBAC on Hub and Project separately |

## References

- [Azure AI Foundry overview](https://learn.microsoft.com/en-us/azure/ai-studio/what-is-ai-studio)
- [Hub/Project architecture](https://learn.microsoft.com/en-us/azure/ai-studio/concepts/ai-resources)
- [Model catalog](https://learn.microsoft.com/en-us/azure/ai-studio/how-to/model-catalog-overview)
