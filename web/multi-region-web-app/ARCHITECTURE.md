# Multi-Region Web Application - Detailed Design

## Overview
This document provides detailed design notes for the multi-region web application implementation. It describes the regional topology, failover behavior, monitoring design, security controls, and the trade-offs involved in deploying App Service workloads across two Azure regions.

Both formats deploy two Linux web apps on separate plans. The regional apps and their optional staging slots share the configured .NET version and default to .NET 10. Traffic Manager routes to the production apps. Staging slots do not receive Traffic Manager traffic.

## Architecture Diagram

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                                 Internet                                     │
└───────────────────────────────┬──────────────────────────────────────────────┘
                                │ DNS
                                ▼
                    ┌────────────────────────────┐
                    │ Azure Traffic Manager      │
                    │ Priority Routing Profile   │
                    └──────────────┬─────────────┘
                                   │
                      ┌────────────┴────────────┐
                      │                         │
                      ▼                         ▼
      ┌──────────────────────────┐   ┌──────────────────────────┐
      │ Primary Region           │   │ Secondary Region         │
      │ (for example East US)    │   │ (for example West US 2)  │
      │                          │   │                          │
      │  ┌────────────────────┐  │   │  ┌────────────────────┐  │
      │  │ App Service Plan   │  │   │  │ App Service Plan   │  │
      │  │ Linux Web App      │  │   │  │ Linux Web App      │  │
      │  │ Optional Slot      │  │   │  │ Optional Slot      │  │
      │  └─────────┬──────────┘  │   │  └─────────┬──────────┘  │
      │            │             │   │            │             │
      │            ▼             │   │            ▼             │
      │  ┌────────────────────┐  │   │  ┌────────────────────┐  │
      │  │ SQL Server         │  │   │  │ SQL Server         │  │
      │  │ SQL Database       │  │   │  │ SQL Database       │  │
      │  └────────────────────┘  │   │  └────────────────────┘  │
      │                          │   │                          │
      │  ┌────────────────────┐  │   │  ┌────────────────────┐  │
      │  │ Key Vault          │  │   │  │ Key Vault          │  │
      │  │ App Insights       │  │   │  │ App Insights       │  │
      │  └────────────────────┘  │   │  └────────────────────┘  │
      └──────────────────────────┘   └──────────────────────────┘
                     \                          /
                      \                        /
                       └──── Shared Log Analytics ────┘
```

## Design Decisions

### 1. Two-Region Active-Passive Topology
**Decision**: Deploy matching regional stacks and use Traffic Manager priority routing.

**Rationale**:
- Keeps the architecture aligned with common failover patterns
- Lower operational complexity than true active-active write scenarios
- Clear production-to-standby model for teams beginning regional resiliency adoption
- Works well with App Service endpoints and regional health probes

**Trade-offs**:
- Secondary region may be underutilized during normal operation
- DNS failover is not instantaneous
- Data synchronization is still an application and database design concern

### 2. Traffic Manager for Global Routing
**Decision**: Use Azure Traffic Manager instead of Front Door in the baseline implementation.

**Rationale**:
- Shows a DNS-based alternative to the Front Door path in current [Microsoft multi-region guidance](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/multi-region-app-service/multi-region-app-service)
- Simpler DNS-based routing model
- Lower cost and operational complexity
- Adequate for showing regional failover concepts

**Trade-offs**:
- Does not provide layer 7 acceleration or WAF
- DNS caching affects failover experience
- Health probing is endpoint-based, not deep app transaction-based

### 3. Regional Duplication of Supporting Services
**Decision**: Deploy per-region Key Vault, Application Insights, SQL Server, and SQL Database.

**Rationale**:
- Preserves regional isolation
- Supports per-region ownership and blast radius reduction
- Reflects realistic production architectures where dependencies also need resiliency
- Helps document the next step toward data replication and regional failover

**Trade-offs**:
- Higher cost
- More operational artifacts to manage
- Additional work required for true data recovery and consistency

### 4. Shared Log Analytics Workspace
**Decision**: Centralize logs into one workspace while keeping regional app telemetry separated by instance.

**Rationale**:
- Simplifies operational review across both regions
- Reduces fragmentation in troubleshooting
- Preserves region-specific Application Insights while enabling centralized querying

**Trade-offs**:
- Shared operational dependency across regions
- Retention and ingestion costs concentrate in one workspace

## Request Flow

### Normal Operation
1. The client resolves its configured hostname through Traffic Manager
2. Traffic Manager returns the primary regional endpoint
3. Requests go directly to the primary web app; for HTTPS the requested hostname needs a binding and matching certificate on both apps, not supplied here
4. Application uses regional services such as SQL, Key Vault, and monitoring
5. Telemetry flows to the shared operational workspace and regional app insights resources

### Failover Operation
1. Traffic Manager health probes detect primary endpoint failure
2. DNS responses begin returning the secondary regional endpoint
3. New client requests are routed to the secondary region
4. Secondary application stack serves traffic
5. Recovery behavior depends on the application’s data replication and state strategy

## Regional Resource Model

### Web Tier
Each region contains:
- One App Service plan
- One Linux web app
- Optional staging slot
- Managed identity

### Data Tier
Each region contains:
- One SQL logical server
- One SQL database
- Broad SQL firewall rule allowing Azure service access; not restricted to this deployment
- Azure AD administrator configuration

### Security and Secret Management
Each region contains:
- One Key Vault
- Managed identity access model ready for secret retrieval extension

### Monitoring
Each region contains:
- One Application Insights instance linked to a shared Log Analytics workspace

## Reliability Considerations

### Failover Expectations
- Traffic Manager health checks are periodic
- DNS TTL impacts how quickly clients observe failover
- Existing client connections are not forcibly moved
- Recovery time objective depends on DNS behavior, application readiness, and data model

### Data Resiliency
This baseline deploys separate regional databases but does not implement:
- Auto-failover groups
- Active geo-replication
- Bidirectional synchronization
- Conflict resolution

For production, database replication strategy must be selected explicitly.

### Application State
Applications should avoid storing session state locally in App Service instances. Use:
- Distributed cache
- Durable storage
- Stateless request processing
- Externalized session/token stores

## Security Model

### Web Security
- HTTPS-only enforced for both web apps
- Managed identities enabled for service-to-service access
- Opportunity to add access restrictions, private endpoints, and VNet integration

### Data Security
- Azure AD administrator enabled on both SQL servers
- Minimum TLS version enforced
- Firewall rule included for Azure service access
- Key Vault used for secret management pattern readiness

### Perimeter Security
This baseline does not include:
- Azure Front Door
- Web Application Firewall
- Application Gateway
- DDoS Network Protection
- Private networking

These should be layered in for higher security requirements.

## Operational Guidance

### Deployment Strategy
Recommended delivery approach:
- Deploy infrastructure in both regions
- Deploy app to staging slots if enabled
- Validate health endpoints in each region
- Swap to production in primary, then standby
- Test Traffic Manager failover on a scheduled basis

### Monitoring Strategy
Monitor:
- Traffic Manager endpoint health
- App Service availability and response time
- SQL availability and DTU/vCore metrics
- Application exceptions and dependency failures
- Regional divergence in performance patterns

### Runbooks
Recommended operational runbooks:
- Planned failover
- Unplanned regional outage response
- Primary region restoration and failback
- Data validation after failover
- DNS troubleshooting and endpoint health diagnostics

## Known Limitations of This Implementation
- No SQL failover group or geo-replication
- No Azure Front Door or WAF
- No VNet integration or private endpoints
- No deployment automation pipeline
- No cache/session-state externalization
- No blue-green orchestration beyond optional regional staging slots

## Recommended Extensions
- SQL failover groups or active geo-replication
- Azure Front Door Standard/Premium with WAF
- Private endpoints for SQL and Key Vault
- Regional VNet integration for App Service
- Shared Redis cache for session or state coordination
- CI/CD orchestration for controlled cross-region rollout
- Synthetic monitoring and chaos/failover testing
