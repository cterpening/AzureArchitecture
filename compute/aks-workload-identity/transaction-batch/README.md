# Bounded transfer batches on AKS

AKS pulls queue messages into short-lived Java workers. Each worker uses Jakarta JMS on **Azure Service Bus Premium** and JDBC to an existing Azure SQL Managed Instance. The queue delivery and SQL transaction have separate commit points. A transfer receipt and both account balance changes share one SQL transaction. Redelivery of a committed transfer verifies the original debit, credit and amount, then settles the message without moving funds again. [High-volume batch transaction processing](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/process-batch-transactions) · [Azure Service Bus JMS developer guide](https://learn.microsoft.com/en-us/azure/service-bus-messaging/jms-developer-guide)

## Provision the worker identity and queue

Set the optional `transaction_batch` in Terraform or `transactionBatch` in Bicep on the parent AKS Workload Identity starter. Both AVM variants expose the same profile. Use the globally unique Service Bus namespace name and the existing managed instance hostname and database.

```hcl
transaction_batch = {
  namespace_name = "finance-transfer-prod"
  sql_host       = "retail.<dns-zone>.database.windows.net"
  database       = "retail"
}
```

Bicep accepts `namespaceName`, `sqlHost` and `database`. Export the value of `transaction_batch_contract` or `transactionBatchContract` as `contract.json`. The deployment creates a one-unit Premium namespace with local key authentication disabled, queue `transfers`, one managed identity and a federation for `system:serviceaccount:batch:transfer-worker`. The identity receives only Azure Service Bus Data Receiver on the queue. Give the producer a separate queue-scoped Azure Service Bus Data Sender grant. Configure DNS, subnet routes and any private endpoints for the AKS-to-broker/managed-instance path. Paid Premium messaging, AKS and SQL capacity remain active between batch runs.

On the existing SQL Managed Instance, run [schema.sql](schema.sql) in the named database. An Entra SQL administrator must create a user for the deployed batch identity, verify its object ID against the contract's `principalId`, and grant SELECT and INSERT on `dbo.BatchReceipt`, and SELECT and UPDATE on `dbo.BatchAccount`. Seed the business accounts from the authoritative ledger. Use an Azure Container Registry accessible to the cluster and give the kubelet pull access to the repository. The worker obtains broker and SQL tokens through its federated identity. It reconnects with a fresh token on the next Job.

## Publish and drain a batch

For each transfer, send a persistent **JMS TextMessage** containing `UUID|DEBIT_ACCOUNT|CREDIT_ACCOUNT|POSITIVE_INTEGER_CENTS`. Publish one stable UUID per business transaction across every resend. The debit and credit account must differ. Keep the application's keys and statements in a backup-protected managed database. Removing transfer receipts during the broker or source replay window would permit duplicates.

Build and publish the default `production` image from this directory. Render a Kubernetes Job with the published digest and the deployment contract. The job name should identify the run.

```sh
python render.py contract.json --name transfers-042 --image registry.example/jobs/transfer@sha256:<64-hex-digest> --max-messages 32 --parallelism 4 --completions 8 > job.json
kubectl apply -f job.json
kubectl -n batch wait --for=condition=complete job/transfers-042 --timeout=30m
kubectl -n batch logs -l job-name=transfers-042 --tail=-1
```

That run starts at most four workers at once and processes at most 256 message deliveries. Workers exit after three seconds without a delivery, so later arrivals need another run. On a transient database failure or interrupted process, the unsettled message becomes eligible for redelivery. If two pods race to insert a receipt, the database primary key arbitrates and the retry verifies the stored payload. Permanent failures such as unknown accounts, insufficient funds, malformed input or a reused ID with different contents are retried by the broker and eventually move to the dead-letter queue after its configured eight deliveries. Investigate those messages and reconcile receipts and balances before reprocessing. The ledger does not coordinate a distributed broker/database transaction.

The sample covers the worker, queue, SQL consistency and bounded parallelism. Configure backups, instance failover, cross-region queue routing, sustained load tests and production monitoring for the required throughput and recovery objectives.

## Local verification

Run `python tests/verify.py --kind <kind-executable>` with Docker and kubectl. The script creates and removes a dedicated kind cluster and fixture containers. It loads 64 distinct business transfers and one extra copy of an existing transfer into a real Apache Artemis AMQP 1.0 queue. A Kubernetes pod commits the first SQL transaction and waits before JMS settlement. The harness forcibly deletes that pod and starts replacement Kubernetes Jobs using the same Java receiver, JDBC code and real TDS database. It checks that the broker explicitly marks the interrupted delivery as redelivered, that the receipt causes a no-op, that all accounts agree with the independent money control, that three invalid operations leave SQL unchanged, and that the queue is empty.

The expected control is 64 receipts moving 2,208 cents, with closing balances of 17,792 and 3,208 cents. The first transfer is redelivered after pod termination and its existing receipt prevents a second debit. The fixture uses Apache Qpid JMS against Artemis and Babelfish's SQL Server wire protocol. Azure uses Microsoft's JMS connection factory and Entra token authentication. Microsoft's local Service Bus emulator does not support JMS. Exercise the workload with Premium Service Bus, production SQL Managed Instance, the federated identity, a realistic data volume and a planned worker termination before claiming a live throughput or recovery figure. [Service Bus emulator limitations](https://learn.microsoft.com/en-us/azure/service-bus-messaging/overview-emulator)

Run `python tests/check_profile.py --bicep <bicep-executable>` for both Bicep variants and the rendered Job, and `terraform test` in each Terraform variant for the queue, access boundary and disabled default.
