# Architecture Decision Record — Azure AI Content Safety

## Status
Accepted

## Context
Applications using generative AI must moderate user-generated prompts and model outputs to prevent harmful content from being produced or displayed. Azure AI Content Safety provides a purpose-built API for this use case.

## Decision
Deploy AI Content Safety as the primary moderation layer, with Azure OpenAI (gpt-4o) as the generation backend. Both services use private endpoints and deny public network access.

## Key Design Decisions

### 1. Network Isolation (Private Endpoints)
Both Content Safety and OpenAI have `publicNetworkAccess: Disabled`. All API calls must originate from within the VNet via private endpoints. This prevents direct internet-facing exposure of moderation keys.

### 2. Severity Thresholds
The Content Safety API returns severity scores 0–7 for each category. Application logic must define threshold policies (e.g., block >= 4, warn >= 2). These are application-level decisions not captured in IaC.

### 3. OpenAI Pairing
The pattern includes Azure OpenAI alongside Content Safety to represent a complete moderation pipeline:
1. Analyze user prompt with Content Safety before sending to OpenAI
2. Analyze model output with Content Safety before returning to user

### 4. S0 SKU for Content Safety
S0 is the only production SKU for Content Safety. Free tier (F0) is limited to 5,000 calls/month.

## Consequences
- **Positive**: Blocks harmful content at both input and output of the generation pipeline
- **Positive**: Private endpoint access eliminates public attack surface
- **Negative**: Adds ~50–100ms latency per moderation call
- **Trade-off**: Threshold configuration is application-level — IaC deploys infrastructure only

## References
- [Azure AI Content Safety overview](https://learn.microsoft.com/azure/ai-services/content-safety/overview)
- [Content Safety quickstart](https://learn.microsoft.com/azure/ai-services/content-safety/quickstart-text)
- [Integrate with Azure OpenAI](https://learn.microsoft.com/azure/ai-services/content-safety/concepts/content-safety-with-openai)
