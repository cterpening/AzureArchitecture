# SQL operations reference

These examples run after the Terraform or Bicep deployment. Adjust the database, identity, thresholds, and queries for the target environment.

## Database roles

```sql
CREATE USER [app-service-name] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [app-service-name];
ALTER ROLE db_datawriter ADD MEMBER [app-service-name];

-- Grant specific stored procedures
GRANT EXECUTE ON [stored_procedure_name] TO [app-service-name];
```

## Azure Monitor queries

Use the target workspace after enabling Azure Monitor auditing. Substitute the database name and look for a known query to verify end-to-end delivery. Access to audit records can expose SQL statements and account names. [Azure SQL audit record fields](https://learn.microsoft.com/azure/azure-sql/database/audit-log-format)

```kusto
AzureDiagnostics
| where TimeGenerated > ago(1h)
| where Category == "SQLSecurityAuditEvents" and database_name_s == "AppDatabase"
| project TimeGenerated, database_name_s, action_name_s, server_principal_name_s, client_ip_s, statement_s
| top 100 by TimeGenerated desc
```

For a failed authentication check, filter for the failed-login action (`action_id_s == "LGIF"`). For slow audited statements, filter `duration_milliseconds_d > 5000` and group by database. If a workload uses Query Store diagnostics to investigate query performance, check the exported category and the schema in the destination workspace first.

## Example alerts

Create metric alerts against the database resource ID. Example thresholds are average `cpu_percent` above 80%, average `dtu_consumption_percent` above 90% for a DTU database, or total `connection_failed_user_error` above 10 in a five-minute window. Failed user connections can include incorrect credentials and firewall rejections. Check the audit records to distinguish the failure. Attach the team's action group for alert delivery. [Supported Azure SQL Database metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-sql-servers-databases-metrics)

## Database checks

Run in the target database after authenticating. TDE can also be checked through the deployment guide's Azure CLI command. Match the application principal by name after granting its SQL role.

```sql
SELECT name, is_encrypted
FROM sys.databases
WHERE name = DB_NAME();

SELECT name, type_desc, authentication_type_desc
FROM sys.database_principals
WHERE name = N'app-service-name';
```

Check the server audit and alert policies using the [deployment guide](DEPLOYMENT.md). Generate a test event to verify that the selected audit destination receives it.
