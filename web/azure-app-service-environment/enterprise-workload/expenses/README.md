# Private expense reports on App Service Environment

The enterprise ASE's HTTPS Application Gateway and prevention-mode WAF direct `/expenses` and `/expenses/*` to a separate expense web app on the existing Isolated plan. The web app takes the employee object ID from App Service authentication, calls an internal manager directory with its managed identity, and writes the report to Azure SQL Database. A separate identity reads the employee-to-manager mapping. The ILB ASE serves both apps privately. The SQL server accepts Entra authentication over a private endpoint. [Architecture Center secure web applications](https://learn.microsoft.com/azure/architecture/example-scenario/apps/fully-managed-secure-apps), [App Service access restrictions](https://learn.microsoft.com/azure/app-service/overview-access-restrictions)

## Provision and deploy

1. Follow the [enterprise workload deployment](../README.md). Add `expense_sql_admin = {login = "Expenses SQL Operators", object_id = "<group-object-id>"}` to the Terraform inputs, or supply `expenseSqlAdmin` with `login` and `objectId` to Bicep. The deployment adds the two apps, their identities, an Entra-only SQL server/database, a SQL private endpoint, its VNet-linked `privatelink.database.windows.net` zone, SQL diagnostics and a private deployment-agent subnet at `10.68.4.0/27` with a NAT gateway for outbound access. The expense and catalog paths share the listener and certificate. Choose a deployment name for which the generated SQL server name is available. This uses Private Link for the managed database traffic in the reference design.
2. Bootstrap the schema from a connected administrator runner. Connect as the configuration's SQL Entra administrator, and run these SQLCMD scripts against the **expenses** database. Supply the two managed identity object IDs from the `expense_principals` / `expensePrincipals` output. The first script creates idempotent schema objects and two database roles. The second maps Entra users to those roles. The web role can execute the submit and read procedures. The directory role can execute only the manager lookup. [Create Azure SQL users](https://learn.microsoft.com/sql/t-sql/statements/create-user-transact-sql)

   ```bash
   sqlcmd -G -b -S "tcp:expenses-$NAME.database.windows.net,1433" -d expenses -i sql/schema.sql
   sqlcmd -G -b -S "tcp:expenses-$NAME.database.windows.net,1433" -d expenses \
     -v WebPrincipal="$WEB_OBJECT_ID" DirectoryPrincipal="$DIRECTORY_OBJECT_ID" -i sql/principals.sql
   ```

3. Using the administrator's data connection, populate `expenses.EmployeeDirectory` with the Entra object ID, manager display name and manager email for each participating employee. The sample keeps this explicitly maintained mapping in private SQL. It does not request directory-wide Microsoft Graph permissions.
4. Register an authorized Linux Azure DevOps agent without an inbound public endpoint in the `expense-agents` subnet. Give it DNS and route access to the ILB ASE publishing endpoints and outbound HTTPS to Azure DevOps. Create the `private-expense-agents` pool, protected `private-expense-deployment` environment, and a workload-identity-federated service connection with permission to deploy the two expense sites. Configure `resourceGroup` and `deploymentName` in the `private-expense-target` variable group. Protect the pool, environment and connection with branch-control checks on the repository's main branch.
5. Point the pipeline at [azure-pipelines.yml](azure-pipelines.yml). CI packages Node dependencies from the lockfile and publishes one ZIP and checksum. The connected agent verifies the downloaded bytes and deploys the same ZIP to the directory and web apps in order. Each site uses its configured role. SCM permits the agent subnet only, and FTP and SCM basic authentication are disabled. The directory's application endpoint accepts only ASE traffic with a token issued to the expense web app's managed identity. The web app's application endpoint accepts the gateway subnet and an authenticated user. Confirm the shared gateway's expense backend is healthy after the package and database schema are deployed.
6. Submit a report over the shared public hostname using an Entra user access token for the web registration. The same caller can read it with `GET /expenses/<report-id>`. Retrying the same report ID and body returns the stored report. A different body with that ID returns HTTP 409.

   ```bash
   curl -fsS "https://$LISTENER/expenses" -H "Authorization: Bearer $USER_TOKEN" \
     -H "Idempotency-Key: $REPORT_UUID" -H 'Content-Type: application/json' \
     -d '{"amountCents":1250,"description":"Rail fare"}'
   ```

## Verify locally

The full-graph Terraform suite and Bicep snapshots in the [parent workload](../README.md) exercise the new route, separate application and publishing access restrictions, SQL Private Link and Entra authentication. The original catalog and zonal variants remain independently testable through the same entry points.

Run `python tests/exercise.py` from this directory with Docker Compose, Node/npm, Python and OpenSSL. Use `--openssl` or `--npm` for explicit tool paths. To reuse a built release, first run `python package.py <directory>`, then add `--release <directory>` to the exercise. The fixture uses SQL Server Developer Edition in a disposable Linux container, a verified TLS proxy, and isolated frontend, API, SQL and publishing networks. It posts the actual ZIP over the isolated CI network, starts both application roles from its contents and uses real SQL permissions and stored procedures. It tests spoofed ownership, cross-employee reads, duplicate and conflicting submissions, private-only routes and recovery after a database restart.

The local adapters model App Service authentication, managed identity, the Kudu package receiver and the gateway routing rules. Local SQL connections use encrypted, role-specific SQL logins with a fixture certificate. The Azure deployment uses Entra access tokens and validates the Azure SQL certificate. Azure WAF policy execution, federated deployment, private Azure DNS/ILB, Entra users and production sign-in still need a connected run.
