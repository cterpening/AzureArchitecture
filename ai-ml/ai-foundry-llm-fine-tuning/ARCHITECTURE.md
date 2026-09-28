# Architecture Decision Record — LLM Fine-Tuning on Azure AI Foundry

## Status
Implemented

## Context

Fine-tuning allows organizations to adapt foundation models (GPT-4o-mini, Phi-3, Llama) to domain-specific terminology, tone, and task formats without training from scratch. Azure AI Foundry Hub provides the orchestration layer for fine-tuning jobs with managed compute provisioning.

## Key Decisions

### 1. AI Foundry Hub kind
`kind = "Hub"` on `azurerm_machine_learning_workspace` creates an AI Foundry Hub (distinct from a regular AML workspace). Hub workspaces are the recommended container for AI Foundry projects and fine-tuning workflows.

### 2. Azure OpenAI as base model provider
The `azurerm_cognitive_account` with `kind = "OpenAI"` provides the Azure OpenAI endpoint. Fine-tuning jobs reference this endpoint for base model access and for deploying the fine-tuned model post-training.

### 3. ADLS Gen2 (HNS enabled)
Training data (JSONL files), validation sets, and model checkpoints are stored in ADLS Gen2. HNS enables directory semantics for organized checkpoint management.

### 4. GPU compute not pre-provisioned
Fine-tuning GPU compute (NC/ND series) is provisioned on-demand by the AI Foundry service during job execution. Pre-provisioning GPU compute clusters adds cost when idle. Users submit fine-tuning jobs via the portal or CLI — compute is managed automatically.

## Deviations from Reference Architecture
- AI Foundry Project resource not provisioned via Terraform (requires Hub to exist first; create via portal or `az ml project create` post-deployment)
- Fine-tuned model deployment not automated (requires SDK post-training)
