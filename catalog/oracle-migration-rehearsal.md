# Oracle migration rehearsal

Use a restored test database and record its Oracle release, patch level, database and operating-system architecture, encryption requirements, maintenance window, recovery objectives and application service name. The two articles describe different targets. Keep the source and destination identifiers, Oracle privileges and credentials in the migration team's environment. [Azure VM architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-azure-iaas) · [Exadata Database@Azure architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-odaa-exadata)

## Oracle on an Azure VM

For a supported physical Data Guard migration, have the database owner prepare a primary and a physical standby. On both databases collect the role and open mode. On the standby collect two time-separated observations of redo transport and apply while the source has activity. Keep the collection times and the standby time zone alongside the output.

```sql
SELECT db_unique_name, database_role, open_mode, switchover_status
FROM v$database;

SELECT name, value, datum_time, time_computed
FROM v$dataguard_stats
WHERE name IN ('transport lag', 'apply lag')
ORDER BY name;
```

Check that each observation came from the intended database. If the standby's `DATUM_TIME` stops advancing, investigate transport before interpreting a low lag reading. A recent transport reading and an acceptable apply lag answer different questions. The database owner supplies the rehearsal thresholds. [Oracle lag metrics](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/V-DATAGUARD_STATS.html) · [Oracle transport guidance](https://docs.oracle.com/en/database/oracle/oracle-database/26/haovw/redo-transport-troubleshooting-and-tuning.html)

Commit a synthetic transaction through the normal application connection and retain its stable ID, amount, expected detail rows and receipt. During the approved rehearsal, have the database owner perform the supported switchover. Reconnect through the application service, confirm the original receipt and related rows, then commit and read back a second transaction. Record the elapsed interruption and verify that the former primary is following the new primary. Rehearse the return path after redo has caught up and check both receipts again. The owner decides whether the measured recovery satisfies the agreed objectives.

## Oracle Exadata Database@Azure

Select the exact source and target releases, physical or logical migration method, Exadata VM cluster, target database home, service network, backup destination and wallet arrangements. Confirm support for the combination in the installed Zero Downtime Migration (ZDM) release. Prepare a response file using the matching vendor template and keep it outside Git. [Microsoft target architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/idea/migrate-oracle-odaa-exadata) · [Oracle ZDM migration guide](https://docs.oracle.com/en/database/oracle/zero-downtime-migration/26.1/zdmug/migrating-with-zero-downtime-migration.html)

1. Have the migration owner run the source- and target-specific ZDM job with `-eval`. Save the job ID, method, response-file revision and per-phase outcome. Resolve failed connectivity, compatibility, storage or credential checks and repeat evaluation. An evaluation exercises only a subset of migration phases.
2. Run the approved rehearsal on the restored test source. Capture transfer duration and, for an online migration, the synchronization position and lag before cutover. For a logical migration, retain the premigration advisor findings and resolution for any object types or features that affect the application.
3. Compare the schema and application-specific row totals, transaction IDs and control totals at the same consistency point. Reconnect a test application to the target service, repeat the read/write checks above and record interruption time. Have the application owner verify the agreed rollback or recovery procedure for this method.

| Evidence to retain | Acceptance question |
| --- | --- |
| Source and target roles, timestamps and job phases | Did the observed state match the intended step, and did every required precheck succeed? |
| Synthetic receipts and reconciled totals | Did every committed transaction arrive once with the expected contents? |
| Client interruption and reconnection observations | Did the normal application connection recover within the agreed time? |
| Return-path test and named owner | Can the team recover after a failure at the rehearsed stage? |

The [Azure Migrate Oracle target](../hybrid/azure-migrate/README.md#private-oracle-migration-target) supplies the VM, routing and synthetic receipt rehearsal. Its role reversal and measured interruption need a licensed physical standby pair. The [Exadata migration profile](../hybrid/azure-migrate/README.md#exadata-databaseazure-migration) supplies the cluster binding, ZDM evaluation checks and a local Oracle Data Pump rehearsal. An actual source-to-Exadata migration and rollback remain owner-run validations.
