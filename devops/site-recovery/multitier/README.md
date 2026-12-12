# Recover a regional three-tier application in database-first order

The optional profile adds an Azure Site Recovery recovery plan and a priority Traffic Manager profile to this starter. The recovery plan consumes the names of replicas already protected in the starter's source fabric and protection container. Supply separate groups for the data, business and web tiers, and one regional frontend hostname per region. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/multi-tier-app-disaster-recovery)

## Connect the existing tiers

Configure and verify ASR replication for each source VM, including its data disks, boot configuration, target subnet, load-balancer membership and a healthy recovery point. Both regional frontend IPs need DNS names, valid application certificates and reachable HTTPS port 443. Permit Traffic Manager probes. Each frontend must allow application traffic only while its business and data tiers are ready. Azure can return degraded endpoints when every endpoint is unhealthy. [Traffic Manager health checks](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-monitoring)

In Terraform set `multitier_recovery` with `dns_label`, `primary_host`, `secondary_host`, and the lists `data_items`, `business_items` and `web_items`. In Bicep, set `multitierRecovery` with the corresponding camel-case fields. Use ASR protected-item names from the primary vault container. Supply distinct members and regions. Preview with the starter's Terraform or Bicep entry point and the corresponding AVM variant for your installation.

The plan creates shutdown and failover groups, then three boot groups. A manual action at the end of the database group applies to test, planned and unplanned failovers in either direction. It holds the business and web groups until the recovered database matches an acknowledgement the application owner recorded independently. Traffic Manager checks the regional frontends at `/ready` over HTTPS and prefers the primary. Its probe interval and DNS TTL are each 30 seconds. Azure convergence, client DNS caching and replication lag affect the actual recovery time.

## Execute and reverse a cutover

1. Before an exercise, save an acknowledged synthetic order ID, receipt and amount outside the source region. Monitor the age of the last replicated point. Use a separate isolated network and private test hostnames for an ASR test failover.
2. During an actual cutover, fence the former writer. Select a suitable recovery point and start the plan. Stop at the database post-action. In the recovered environment, install `python-tds`, set `SQL_HOST`, `SQL_DATABASE`, `SQL_USER`, `SQL_PASSWORD` and `SQL_CA_FILE` using an authorized connection with certificate validation. Set `SQL_PORT` for a nonstandard listener. Run `python verify_watermark.py <order-id> <receipt> <cents>` against the sample order schema. It reads the acknowledgement and tests writability in a rolled-back transaction. Adapt the query and least-privilege database role to the production application's receipt model.
3. Resume only after the check succeeds. Let the business and web groups start, verify `/ready` through the regional load balancer and read the saved order via the public name. Submit a new synthetic transaction, retain its returned receipt and read it back. Record the confirmed watermark, DNS result, RTO and RPO.
4. To fail back, keep the former primary fenced. Reprotect and synchronize the recovered state in the reverse direction, including the new transaction. Verify the reverse replication status. Perform an ordered planned failback, check the new receipt, verify the old writer is fenced and enable traffic only after the returned environment passes the same tests. Switching DNS before reverse synchronization can discard orders. [Azure VM failback and reprotection](https://learn.microsoft.com/en-us/azure/site-recovery/azure-to-azure-how-to-reprotect)

## Run the local exercise

```sh
python -m pip install python-tds==1.17.1
docker build -f tests/Dockerfile -t ordered-dr-api:local .
python tests/exercise.py
python tests/check_plan.py --bicep bicep
python tests/check_plan.py --bicep bicep --variant AVM_Bicep
```

The drill uses a TDS-compatible Babelfish database with PostgreSQL physical streaming replication, independent web and business-tier containers, and a local priority health router. It pauses replay, proves an unready destination refuses writes, resumes replication and fences the source before promotion. It accepts a new order after cutover, reprotects against that new writer and verifies all three receipts after return. Local stores and probe timing exercise the application contract. Managed ASR disk replication, SQL Server guest behavior, Azure Traffic Manager DNS and regional load balancer setup need an Azure pilot.
