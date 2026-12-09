# WordPress network and credential flow

A private App Service hosts WordPress and Azure Database for MySQL Flexible Server stores site data. An operator can install and verify the site over a private connection before enabling its optional Front Door endpoint. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-app-service)

```mermaid
flowchart LR
    User["Visitor"] --> Edge["Optional Front Door Premium and WAF"]
    Edge -->|"Approved Private Link"| App["WordPress on App Service"]
    Operator["Private operator network"] -->|"App and SCM private DNS"| App
    App -->|"VNet integration and private DNS"| SQL["MySQL · wordpress database"]
    App -->|"Managed identity"| Vault["Key Vault · two runtime secrets"]
    App --> Files["Persistent App Service files and uploads"]
```

**Bootstrap.** Infrastructure creates the site, database and network paths. The bootstrap administrator connects to MySQL from a network with private DNS resolution and gives the dedicated WordPress user access to the WordPress database. The application obtains that user's password and the initial WordPress owner's password from separate Key Vault references. Database administrative credentials are confined to the deployment and bootstrap steps. [Database bootstrap script](scripts/bootstrap_database.py)

**Publish.** Enable the site after the database user is ready. For public ingress, the route forwards HTTPS to the App Service hostname and uses the Front Door Private Link connection after approval. The WAF restricts administrative paths according to the supplied operator address ranges. Private DNS and App Service VNet integration remain necessary for application-to-database traffic. [Front Door resources](terraform/front-door.tf)

**Recover.** MySQL restore and WordPress file restore are separate operations. A database restore alone can recover site records while leaving media and plugin files out of sync. Restore both sets into a separate environment and confirm a known post, upload and administrative login before changing the serving origin. The [starter guide](README.md) includes first-boot, rotation and acceptance checks.
