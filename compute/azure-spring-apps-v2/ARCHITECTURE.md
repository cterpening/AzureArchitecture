# Architecture Decision Record — Azure Spring Apps Standard (v2)

Azure Spring Apps is in retirement. Basic and Standard closed to new customers on March 17, 2025. Existing estates should plan migration before March 31, 2028. For a new application, evaluate Azure Container Apps or AKS and review Spring-specific dependencies. [Microsoft retirement and migration guidance](https://learn.microsoft.com/en-us/azure/spring-apps/basic-standard/retirement-announcement)

## Status
Accepted

## Context
Java Spring Boot microservices require a managed runtime that handles scaling, service discovery, configuration management, and circuit breaking without the overhead of operating a Kubernetes cluster.

## Decision
Deploy Azure Spring Apps Standard (S0) as the runtime for Java 17 Spring Boot services. Use system-assigned managed identity for credential-free Key Vault access.

## Key Design Decisions

### 1. Standard SKU (S0)
Standard provides:
- Custom domain support
- Managed SSL
- Auto-scaling (manual configuration)
- Integration with Application Configuration Service and Service Registry

Consumption (Serverless) SKU was not chosen as it lacks some enterprise features and has different billing characteristics for sustained workloads.

### 2. Java 17 Runtime
Java 17 is the current LTS. The deployment specifies `Java_17` to lock the runtime version and prevent automatic upgrades.

### 3. System-Assigned Identity for Key Vault
The Spring app uses its system-assigned identity to read secrets from Key Vault. The `Key Vault Secrets User` role is assigned post-deployment. No connection strings in application configuration.

### 4. HTTPS Only
`httpsOnly: true` is set on the app to enforce TLS for all inbound traffic.

### 5. 2 Instances
The active deployment starts with 2 instances for basic high availability. Auto-scale rules should be configured post-deployment based on CPU/memory thresholds.

## Consequences
- **Positive**: No Kubernetes management — Azure handles node provisioning, patching, scaling
- **Positive**: Native integration with Spring Cloud components (Config Server, Eureka)
- **Negative**: Less flexible than AKS for polyglot workloads
- **Trade-off**: Standard SKU has per-vCore hourly cost — evaluate Consumption SKU for dev/test

## References
- [Azure Spring Apps overview](https://learn.microsoft.com/azure/spring-apps/overview)
- [Deploy with Azure CLI](https://learn.microsoft.com/azure/spring-apps/quickstart-deploy-apps)
- [Key Vault integration](https://learn.microsoft.com/azure/spring-apps/tutorial-managed-identities-key-vault)
