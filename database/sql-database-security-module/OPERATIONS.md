# SQL operations reference

These examples run after the Bicep deployment. Adjust the database, identity, thresholds, and queries for the target environment.

## Database roles

```sql
CREATE USER [app-service-name] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [app-service-name];
ALTER ROLE db_datawriter ADD MEMBER [app-service-name];

-- Grant specific stored procedures
GRANT EXECUTE ON [stored_procedure_name] TO [app-service-name];
```

## Azure Monitor queries

```kusto
// Query 1: Audit Trail - Who accessed what when?
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where Category == "SQLSecurityAuditEvents"
| project
    TimeGenerated,
    DatabaseName = ResourceName,
    OperationName,
    PrincipalName = principal_name_s,
    ClientIP = client_ip_s,
    Statement = statement_s
| sort by TimeGenerated desc

// Query 2: Failed Login Attempts
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where OperationName has "AUTHENTICATION" and succeeded_s == "false"
| summarize FailedAttempts = count(), UniqueIPs = dcount(client_ip_s)
          by PrincipalName = principal_name_s, bin(TimeGenerated, 1h)
| sort by FailedAttempts desc

// Query 3: Database Performance Issues
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where Category in ("Timeouts", "Deadlocks", "Errors")
| summarize IssueCount = count(), AvgDuration = avg(duration_ms_d)
          by Category, bin(TimeGenerated, 5m)
| sort by TimeGenerated desc

// Query 4: Long-Running Queries
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where Category == "QueryStoreRuntimeStatistics"
| where tolong(duration_ms_d) > 5000  // Queries > 5 seconds
| summarize Count = count(), AvgDuration = avg(duration_ms_d)
          by query_id_d
| sort by AvgDuration desc
| limit 10
```

## Example alerts

```text
// High CPU Usage
metricAlert:
  MetricName: "cpu_percent"
  Threshold: 80
  Operator: GreaterThan
  Severity: 2 (Warning)

// DTU Exhaustion
metricAlert:
  MetricName: "dtu_consumption_percent"
  Threshold: 90
  Operator: GreaterThan
  Severity: 1 (Critical)

// Failed Logins
metricAlert:
  MetricName: "failed_login_count"
  Threshold: 10
  Operator: GreaterThan
  Severity: 2 (Warning)
```

## Database checks

```sql
-- Test 1: Verify TDE is Enabled
SELECT
  name,
  is_encrypted
FROM sys.databases
WHERE name = 'AppDatabase';
-- Expected: is_encrypted = 1

-- Test 2: Verify Auditing
SELECT
  server_audit_id,
  name,
  is_state_enabled
FROM sys.server_audits;
-- Expected: is_state_enabled = 1

-- Test 3: Verify Threat Detection
SELECT
  name,
  threat_detection_type,
  threat_detection_state
FROM sys.server_threat_detection_policies;
-- Expected: threat_detection_state = 'Enabled'

-- Test 4: Check Database Users
SELECT
  name,
  type_desc,
  authentication_type_desc
FROM sys.database_principals
WHERE type IN ('E', 'X', 'S');
-- Expected: App service managed identity present
```
