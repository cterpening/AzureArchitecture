# Architecture — Azure Virtual Network Manager

## Pattern
Centralized VNet topology and security policy management at scale.

## Key Design Decisions

1. **Subscription scope** — manages all VNets in the subscription
2. **Connectivity + SecurityAdmin** — both access types enabled
3. **Network groups** — dynamic VNet membership by tags/policies
4. **Hub-spoke configs** — define at manager level, apply to groups
