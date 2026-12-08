# <!-- TODO: Architecture Title --> — Architecture Notes

**Source**: <!-- TODO: add a Markdown link to the original Microsoft architecture article. -->

---

## Architecture Diagram

<!-- TODO: Embed or link a diagram. ASCII art is fine for a starter.
     Tools: https://app.diagrams.net/, https://excalidraw.com/

Example ASCII:

    [Client] --> [Front Door / App Gateway]
                        |
                 [App Service / AKS]
                   /          \
             [SQL DB]      [Key Vault]
                |
         [Log Analytics]
-->

```
TODO: Add architecture diagram here
```

---

## Component Details

### <!-- Component Name -->

- **Azure Service**: `<!-- Microsoft.X/y -->`
- **SKU / Tier**: <!-- e.g. Standard S1 -->
- **Purpose**: <!-- What it does in this architecture -->
- **Key Settings**: <!-- Important configuration choices -->
- **Managed Identity**: <!-- Yes / No — what role it gets -->
- **Diagnostics**: <!-- Sent to Log Analytics workspace -->

<!-- Repeat the block above for each significant component. -->

---

## Data Flow

<!-- TODO: Describe the primary data/request flow step by step.

1. Client sends request to ...
2. ... routes to ...
3. ... reads/writes from ...
4. ... emits event to ...
-->

---

## Networking

<!-- TODO: Describe the network topology.
- VNet layout (subnets, address spaces)
- NSG rules that are not obvious from the Terraform
- Private endpoints (which services, which subnets)
- Route tables / UDRs
- Public vs private ingress
-->

---

## Identity & Access

<!-- TODO: List RBAC assignments made by this template.

| Principal | Role | Scope | Why |
|-----------|------|-------|-----|
| Function App identity | Storage Blob Data Contributor | Storage account | Read/write blobs |
-->

---

## Scaling & Performance

<!-- TODO:
- Horizontal scaling triggers
- Vertical sizing guidance
- Caching strategy
- Known bottlenecks
-->

---

## Reliability

<!-- TODO:
- Availability Zones usage
- Multi-region failover (if any)
- Backup and restore approach
- Health probes / circuit breakers
-->

---

## Deviations from Reference Architecture

<!-- TODO: List any intentional deviations from the Microsoft Learn source, and why. -->

| Deviation | Reason |
|-----------|--------|
| <!-- e.g. Consumption plan instead of Premium --> | <!-- Cost optimization for starter --> |

---

## Open Questions / Future Work

<!-- TODO: Capture things that were deferred or need investigation. -->

- [ ] <!-- Item -->
