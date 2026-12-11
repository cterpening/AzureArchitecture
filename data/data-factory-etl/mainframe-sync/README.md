# Replicate a Db2 customer journal to Azure SQL

The source owns customer credit records. A Data Factory pipeline reads a bounded change window through a self-hosted integration runtime, stages it in Azure SQL and applies the entire window and checkpoint in one SQL transaction. A deletion travels as a tombstone. The destination can catch up from a retained source journal after an interruption. This starter covers one table and one direction. [Microsoft architecture](https://learn.microsoft.com/azure/architecture/reference-architectures/migration/sync-mainframe-data-with-azure)

## Source contract

The pilot source schema is in [db2-source.sql](db2-source.sql). Publish an insert, update or delete to `MF.CUSTOMER_CHANGES` in the same source transaction as the business mutation. Lock and increment the stream counter until commit so committed journal IDs start at one, remain contiguous, and follow commit order. A plain identity sequence can expose late commits and gaps. Publish each operation separately, including multiple operations on the same customer. A deletion carries a null credit amount. Retain published IDs through a reconciled target checkpoint and the approved replay period. For an existing population, quiesce the table or take a consistent snapshot, publish those rows as the initial insert window, then release incremental publication at its handoff watermark.

The reader performs two operations on Db2. It captures the highest committed change ID and reads the immutable journal between the previous SQL checkpoint and that boundary. A later source change waits for the next run. Configure a TLS listener, matching certificate name and a select-only account for the approved source journal. The connector may require prebound Db2 packages for this identity. [Microsoft Db2 connector](https://learn.microsoft.com/azure/data-factory/connector-db2)

## Deploy the pipeline

1. Deploy the ETL starter and enable `mainframe_sync` in Terraform or `mainframeSync` in Bicep. Terraform's fields are `server`, `database`, `username`, `certificate_common_name` and `password_secret`. Bicep uses `certificateCommonName` and `passwordSecret`, and takes `sqlAdminLogin` and `sqlAdminObjectId` for the target Entra administrator. Terraform uses its existing SQL Entra administrator. Use a DNS name and port such as `db2.example.org:5046` and a Key Vault secret name for the Db2 reader password. Populate that secret separately. The existing Terraform starter grants the factory Secrets User on its vault. Bicep adds a grant scoped to the named secret.
2. Register an operator-managed Windows host against the deployed `MainframeRuntime`. Obtain its registration key through the factory's authorized management channel. Protect Terraform state that includes runtime registration keys. Configure network routes from the host to the approved Db2 listener, Data Factory and the target SQL endpoint. Where the SQL server uses a private endpoint, verify its DNS and routing from the runtime host. When using approved public egress, scope the SQL firewall rule to the runtime host's address.
3. As database owner, apply [azure-sql.sql](azure-sql.sql) once in the dedicated target database. As the SQL Entra administrator, create a contained user for the actual Data Factory managed identity and grant the permissions below. The owner of the procedure and tables should be the same so ownership chaining applies. Confirm the connected target's database and test the Db2 and Azure SQL linked services from the registered runtime. [Microsoft Azure SQL connector](https://learn.microsoft.com/azure/data-factory/connector-azure-sql-database)
4. Invoke `SyncMainframeCustomers`. Its first two lookups fix the source window. Copy retries replace staging rows only for their ADF run ID. The final procedure checks all expected sequence numbers before applying changes. It rejects a stale checkpoint, missing target update/delete, conflicting insert or invalid amount and rolls back the business rows and checkpoint together. The procedure accepts a lost-acknowledgement retry for a revision already committed. The operator can inspect failed staging rows and remove that exact run ID after confirming its terminal status and a successful replacement run.
5. At acceptance, hold source updates briefly or use an approved transaction-consistent source export. Export `CUSTOMER_ID,CREDIT_CENTS` from both stores to UTF-8 CSV with that header. Read the source watermark from the same snapshot and the destination watermark from the same transaction as its export. Compare the files and archive the JSON and ADF run IDs. The comparison rejects a differing watermark, missing/extra customer, duplicate ID or differing value.

```sql
CREATE USER [adf-example] FROM EXTERNAL PROVIDER;
GRANT SELECT ON dbo.MfControl TO [adf-example];
GRANT SELECT, INSERT, DELETE ON dbo.MfStage TO [adf-example];
GRANT EXECUTE ON dbo.MfApply TO [adf-example];
```

```console
python reconcile.py source.csv target.csv 6 6
```

## Local acceptance

From the repository root in PowerShell, run the following with Linux Docker containers. The test uses a disposable SQLite source populated by a transactional journal publisher and a networked Babelfish TDS target. It executes the source queries from the deployed pipeline and the same T-SQL apply procedure used by Azure SQL.

```powershell
$env:FIXTURE_PASSWORD = [guid]::NewGuid().ToString() + 'Aa2'
$compose = 'data/data-factory-etl/mainframe-sync/tests/compose.yaml'
docker compose -p mf-sync-test -f $compose up --build --abort-on-container-exit --exit-code-from proof
docker compose -p mf-sync-test -f $compose down --volumes
python data/data-factory-etl/mainframe-sync/tests/check_profile.py --bicep bicep
```

The test copies only the first change of a three-row window and disconnects. An independent connection rejects the incomplete window. After the retry, it replays an already committed call, processes a new source update after the captured upper bound, and checks that a deleted customer stays deleted. A later invalid delete rolls back an earlier valid update from the same batch. The final source and target agree at watermark 6 with two customers and 2,800 credit cents. The CSV check also detects a deliberately changed customer, missing/extra customer and mismatched watermark.

Live acceptance requires Db2 on the target platform, the registered self-hosted runtime, the deployed Data Factory connector and Azure SQL. Re-run the disconnect, replay and cross-store reconciliation with the pilot source owner's authorization before enabling a schedule.
