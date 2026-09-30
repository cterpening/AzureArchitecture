# Architecture Notes — Deployment Stamps Pattern

## Design Decisions

### Why Deployment Stamps?
The deployment stamps pattern solves several reliability and operational challenges:
- **Blast radius reduction**: A bad deployment or outage affects only one stamp, not all customers
- **Independent upgrade paths**: Canary releases deploy to stamp 01, then roll forward to remaining stamps
- **Tenant isolation**: Stamps can be dedicated to specific customers, regions, or SLA tiers
- **Scale ceiling bypass**: When a single stamp reaches resource limits, add another stamp rather than vertically scaling

### for_each vs count for Stamps
This pattern uses `for_each` with a computed map rather than `count`:
- Allows adding/removing individual stamps without plan-level index shifts
- Stamp 01 and 02 are stable identities even after adding stamp 03
- Removing stamp 02 does not affect stamp 03 (count-based would renumber)

### Traffic Manager Weighted Routing
Weighted routing distributes traffic proportionally across stamps. All stamps get weight=100 (equal distribution). This allows:
- Shifting traffic gradually during stamp upgrades: set stamp being upgraded to weight=0
- Keeping all stamps warm (no cold-start latency on failover)
- Health probe failover: Traffic Manager automatically removes unhealthy stamps

### App Service Plan P1v3
P1v3 selected for:
- Dedicated compute (no noisy neighbours, unlike Consumption plan)
- VNet integration support (production)
- Auto-scale support per stamp

## Scaling Considerations

| Dimension | Dev (2 stamps) | Production |
|-----------|---------------|-----------|
| Stamp Count | 2 | 4–8 |
| App Service SKU | P1v3 | P2v3 or P3v3 |
| Per-stamp instances | 1 | 3 (auto-scale min) |
| Traffic routing | Weighted | Performance (latency-based) |
| Storage | None | Per-stamp Cosmos DB / SQL |

## Known Gaps (sandbox vs production)

1. No per-stamp database — full stamp isolation requires per-stamp storage (add `azurerm_cosmosdb_account` or `azurerm_mssql_server` per stamp)
2. No auto-scale rules — add `azurerm_monitor_autoscale_setting` per App Service Plan
3. No deployment pipeline — stamps updated independently; CI/CD should deploy one stamp at a time with traffic weight management
4. No Private Endpoints — production should use App Service VNet integration + private Traffic Manager

## References

- [Deployment stamps pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/deployment-stamp)
- [Traffic Manager documentation](https://learn.microsoft.com/en-us/azure/traffic-manager/)
- [App Service scaling](https://learn.microsoft.com/en-us/azure/app-service/manage-scale-up)
