# Health endpoint monitoring architecture

The Linux web app exposes an application-supplied health path. Internal App Service health checks help route traffic to healthy app instances. Application Insights standard web tests independently call the public HTTPS endpoint and feed an availability metric. The alert evaluates that metric across the three probe locations. [Microsoft health-check guidance](https://learn.microsoft.com/en-us/azure/app-service/monitor-instances-health-check) · [Application Insights web tests](https://learn.microsoft.com/en-us/azure/azure-monitor/app/availability-standard-tests)

| Component | Configuration |
| --- | --- |
| App Service | Linux S1 plan by default, Node.js 24, Always On, system-assigned app identity and HTTPS-only access. |
| App instance health | Configurable path, ten failed pings before eviction. Supply the application's health handler. |
| External availability | Standard web test, one GET per location every five minutes, 30-second timeout, HTTP 200 and a valid TLS certificate with at least seven days remaining. The probe IDs are `us-ca-sjc-azr`, `us-va-ash-azr` and `emea-nl-ams-azr`. |
| Alert | Severity 1, five-minute evaluation frequency and a 15-minute average. The threshold defaults to 99%. The alert targets the Application Insights component and links to an action group. |
| Telemetry | Workspace-based Application Insights, web app diagnostic logs and metrics, and an Application Insights connection string in app settings. Log Analytics retention defaults to 30 days. |

The app must be reachable from the selected probe locations. A private ingress design needs reachable private probes. Neither deployment provisions the application package, redundant regions or autoscale rules. [Deployment and local tests](README.md)
