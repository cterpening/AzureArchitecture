# Basic Foundry chat topology

A Foundry project hosts an independently versioned agent. An authenticated web user sends chat turns from one App Service instance. The UI calls the dedicated agent endpoint using its own managed identity, and the agent obtains passages from the Search index with its instance identity. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) · [Microsoft sample release workflow](https://github.com/Azure-Samples/microsoft-foundry-basic/tree/c093f7e58328a134c247619f9ffb304ce61b0e0f)

```mermaid
flowchart LR
    User["Assigned Entra user"] -->|HTTPS| UI["Easy Auth and App Service chat UI"]
    UI -->|Conversation ID and question| Agent["Foundry project hosted agent"]
    Agent -->|Text query| Search["Azure AI Search documents index"]
    Agent -->|Question, passages and recent history| Model["Foundry model deployment"]
    Agent -->|Answer and retrieved titles| UI
    Registry["Private images in ACR"] -->|Managed identity pull| Agent
    Registry -->|Managed identity pull| UI
    Account["Foundry account"] -->|Optional audit logs| Logs["Log Analytics"]
```

| Boundary | Implementation |
| --- | --- |
| Browser to UI | Easy Auth validates a single-tenant user. The UI requires the platform-injected principal ID, checks a CSRF token and binds its signed, secure cookie to that user. Output is rendered as escaped text. The demonstration uses one UI process. A restart issues fresh cookies. |
| UI to agent | The web identity receives Foundry User on the project and ACR pull on the registry. It uses the agent-specific Responses SDK client. The UI allocates each conversation at the service and accepts question text from the browser. |
| Agent to Search and model | The automatically created hosted agent identity receives Search Index Data Reader. The Foundry project identity pulls the agent container. The agent sends up to three indexed extracts and eight recent message items to the account's model. Empty retrieval returns a local explanation without invoking the model. Titles identify the passages retrieved. An operator evaluates whether the answer follows from them. |
| Data and deployment | The Terraform and Bicep entries provision equivalent Azure control-plane resources. Source-controlled Python builds the versioned data-plane definition for the hosted Responses server. The release operator and seed operator have separate tasks and permissions. |

This regional learning design uses identity-protected public service endpoints, one Search replica and a single UI instance. The included Search path uses text retrieval and a dedicated index. Public web grounding with Bing, Foundry IQ knowledge bases, content-level access trimming, private networking, zone resilience, a project Application Insights connection and multi-instance session-key management require separate configuration. Regional Standard matches the repository's local model policy. The source also describes Global Standard and additional grounding options. [Implementation and release guide](README.md) · [Responses runtime contract](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/hosted-agent-contract)

The optional conversation workflow uses private recording and reporting containers, a scheduled Container Apps Job, Content Understanding, a regional embedding deployment and a separate hybrid search index. The query CLI returns recording, speaker and time ranges for each match. [Call analysis and knowledge mining workflow](conversation/README.md)
