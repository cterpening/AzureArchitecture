# CAF assessment

Both infrastructure implementations assign the six standard ownership and classification tags. Both app identities use Entra for Redis and SQL. The SQL logical server, coordinator and cache are reached through private endpoints. Group-scoped administration and contained SQL user grants are described in the [deployment steps](../README.md).

Workspace and Application Insights configuration, two app diagnostic exports, SQL Basic metrics and Redis metrics are enabled by default. The templates provide independent switches for optional monitoring and Redis high availability. The [operating contract](../ARCHITECTURE.md) identifies lock contention, pending write age, replay semantics and retention as workload-specific checks. No Azure deployment, regional outage test or budget alarm was part of local qualification.
