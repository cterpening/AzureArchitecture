# Regional replay for a finance audit feed

Both regional factories run the same `ReplayFinanceAudit` pipeline against the writable database behind one Azure SQL failover-group listener. That database holds the durable source feed, published rows, current owner, checkpoint and run receipts. A SQL transaction advances the checkpoint only after it has copied a contiguous range of source events. The standby can be deployed or redeployed from the shared pipeline definition while the primary continues to work. [Mission-critical Data Factory architecture](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/azure-data-factory-mission-critical)

## Prepare both regions

1. Provide an existing resource group in the recovery region and an Azure SQL failover group containing the finance audit database. Configure both logical servers' Microsoft Entra administrators, recovery networking and failover policy. Supply its **read-write** listener in `sqlListener`. If the database is private, create a reachable integration runtime for each factory and approve its private paths. Each factory needs its own runtime registration or managed endpoints. For a publicly reachable test listener, the built-in `AutoResolveIntegrationRuntime` can be used with an appropriate SQL network policy. The base starter's single-region demonstration SQL database is independent of this profile. [Azure SQL failover-group listeners and recovery](https://learn.microsoft.com/en-us/azure/azure-sql/database/failover-group-sql-db)
2. Populate `config.example.json` with the recovery factory name, region, resource group, SQL database and two runtime names. For either Terraform variant, use the object as `regional_replay`. For either Bicep variant, use `regionalReplay`. Deploy into the primary region. The templates deploy the standby factory in its own resource group and assign each factory a separate system identity. If a runtime needs to exist before the linked-service deployment, provision the named runtime on the corresponding factory and rerun the deployment.
3. Install `recovery.sql` once in the replicated database. For each factory, run the following as the Entra database administrator using its actual principal name. Give the cutover operator execute permission on `dbo.SwitchFinanceFactory` and read access to the control, receipts and results. The factories need only the replay permission. For a recreated factory, bind the database user to the new managed-identity object ID and verify that it resolves to the configured database username.

   ```sql
   CREATE USER [factory-name] FROM EXTERNAL PROVIDER;
   GRANT EXECUTE ON OBJECT::dbo.ReplayFinanceRange TO [factory-name];
   ```

4. Initialize the control row once, before starting any replay. Substitute the two database usernames. Repeated infrastructure deployments reuse this row.

   ```sql
   INSERT dbo.FinanceReplayControl (FeedId, ActiveFactory, StandbyFactory)
   VALUES (1, 'primary-factory-name', 'recovery-factory-name');
   ```

5. The source owner appends immutable finance audit events to `dbo.FinanceReplaySource`. Each event has a contiguous, positive offset beginning at 1, a stable record key and an integer amount in cents. Allocate offsets transactionally with the published events. Retain an independent source archive or producer checkpoint for reconciliation after a forced SQL failover. The sample pipeline copies this feed into `dbo.FinanceReplayResult`. A separate retention or immutability policy is required for production audit obligations.

## Run and recover

From an identity allowed to trigger pipelines, start `ReplayFinanceAudit` with a positive batch size up to 10,000. The SQL connection authenticates as the calling factory. Only the active database user can copy rows. ADF activity retries use the same pipeline run ID and return the committed receipt. A new pipeline run begins at the durable checkpoint.

```sh
az datafactory pipeline create-run -g <primary-group> --factory-name <primary-factory> --name ReplayFinanceAudit --parameters '{"batchSize":1000}'
```

1. Stop new primary triggers and record the latest committed control row, result count, highest event ID and last record key outside the affected region. Record the UTC start of the recovery drill. The templates leave scheduling to the operator.
2. For a primary-factory outage, keep using the writable listener. If SQL is also affected, follow the failover group's runbook to restore a writable database in the recovery region. Compare its control row and source events with the independent receipt and source archive. A forced failover can lose asynchronously replicated transactions. Restore missing immutable source events and reconcile any lost results before promotion. A gap in the visible source causes replay to roll back. A missing tail can only be detected from external evidence.
3. Confirm the recovery identity and runtime reach the listener. As the cutover operator, pass the recorded values into `dbo.SwitchFinanceFactory`. Its update serializes against active replays and checks both owners, epoch, row count and last event ID. A stale comparison requires a fresh reconciliation.

   ```sql
   SELECT ActiveFactory, StandbyFactory, Epoch, LastEventId, PublishedRows, LastRecordKey
   FROM dbo.FinanceReplayControl WHERE FeedId = 1;
   EXEC dbo.SwitchFinanceFactory
       @ExpectedActive = 'primary-factory-name', @NextFactory = 'recovery-factory-name',
       @ExpectedEpoch = 1, @ExpectedEventId = 2, @ExpectedPublishedRows = 2;
   ```

4. Invoke the same pipeline on the recovery factory until a receipt shows zero copied rows. Compare the recovered range with the producer's closed checkpoint. Record the run IDs, first and last offsets, total rows, duplicate count, last record key and elapsed time. A failback uses the same checked promotion with the factories reversed and the new epoch.

   ```sql
   SELECT Factory, Epoch, PreviousEventId, LastEventId, CopiedRows, PublishedRows, LastRecordKey
   FROM dbo.FinanceReplayReceipt ORDER BY Epoch, LastEventId, CopiedRows DESC;
   SELECT COUNT_BIG(*) AS RecoveredRows, COUNT_BIG(DISTINCT EventId) AS UniqueEvents,
          MAX(EventId) AS HighestEventId FROM dbo.FinanceReplayResult;
   SELECT TOP (1) EventId, RecordKey FROM dbo.FinanceReplayResult ORDER BY EventId DESC;
   ```

## Reproduce the local drill

Run `python tests/validate.py --bicep <bicep>` for both Bicep variants and `terraform test` in either initialized Terraform root. With Docker Compose and `python-tds==1.17.1` installed, run `python tests/test_replay.py`. The test calls the production T-SQL procedures as two distinct users in a disposable Babelfish database. It exercises repeated requests, standby denial, stale promotion, old-primary fencing, missing source offsets, rollback, concurrent recovery requests and an empty tail.

The primary publishes offsets 1–2. The recovery identity resumes at 3, then reaches offset 6, record `F`, with six unique rows totaling 148 cents. Bicep snapshots verify two regional factories and identical pipeline bodies. Tenant identity binding, SQL geo-failover, DNS convergence, geographic service availability, recovery time and recovery point require a deployed drill. Model serving, long-term audit archive enforcement and global API rollout are separate parts of the source architecture.
