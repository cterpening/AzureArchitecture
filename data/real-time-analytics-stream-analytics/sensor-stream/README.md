# Process sensor readings on Kubernetes

The ingest service writes an immutable reading and a pending delivery flag in one Cosmos DB item. A relay sends pending items to Kafka keyed by sensor and marks them forwarded after the broker acknowledges replication. An AKS processor persists readings, conflict records and per-partition checkpoints in PostgreSQL. A UTC event-time view includes late arrivals in their original minute. [Reference architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/data-streaming-scenario)

## Azure setup

1. Use an AKS cluster with a trusted registry, OIDC issuer and workload identity enabled. The repository's [AKS baseline](../../../compute/aks-baseline/) provisions the cluster and registry. Verify its effective identity settings before deploying the application. Provide a reachable Cosmos DB for NoSQL account and PostgreSQL Flexible Server in one data resource group. Supply Kafka, for example an existing HDInsight Kafka cluster, with an uncompacted `sensor-readings` topic. Size partitions, replication factor, broker retention and Cosmos throughput for peak arrivals and the longest supported outage.
2. Set the starter's optional Terraform/AVM Terraform `sensor_services` with `resource_group`, `cosmos_account`, `postgres_server` and `workload_principal_id` (the Entra principal **object ID**). In Bicep/AVM Bicep use `sensorServices` with `resourceGroup`, `cosmosAccount`, `postgresServer` and `workloadPrincipalId`. The templates create the `sensorstream` database and `readings` container with `/sensorId` partitioning, a container-scoped Cosmos data contributor role for the ingest/relay identity, and a `sensorstream` PostgreSQL database. Keep the existing account, server and Kafka endpoints reachable from the pods over the intended private network.
3. Create the Kubernetes namespace. Federate the source identity with the cluster issuer, subject `system:serviceaccount:<namespace>:sensor-source`, and audience `api://AzureADTokenExchange`. Pass its **client ID** to the manifest generator. Build the sensor image from this directory, push to ACR and give the cluster pull access.
4. Create the following Kubernetes secrets through your secret-management system. PostgreSQL connection strings must connect to the `sensorstream` database with server certificate verification, for example `sslmode=verify-full sslrootcert=/etc/ssl/certs/ca-certificates.crt`. Give the schema identity create privileges in the target schema. Grant the runtime identity CONNECT, schema USAGE and appropriate table privileges after creation, or set PostgreSQL default privileges before deploying the Job. The processor selects/inserts readings, inserts conflicts and selects/inserts/updates checkpoints. Analytics readers only need access to the serving view.

| Kubernetes secret and key | Contents |
| --- | --- |
| `sensor-ingress/token` | Random bearer token (at least 32 characters) shared with the authorized ingress gateway. |
| `sensor-relay/kafka` | JSON librdkafka configuration with broker endpoints, TLS verification and the producer identity permitted to write `sensor-readings` idempotently. |
| `sensor-process/kafka` | Separate Kafka credentials with read access to the topic and `sensor-projection` consumer group. |
| `sensor-process/postgres` | DSN for the projection runtime role. |
| `sensor-schema/postgres` | DSN used only by the schema Job. |

Deploy with a distinct database and namespace per environment. In the optional `--gateway` argument, provide a preconfigured Gateway API gateway in the same namespace with an HTTPS listener reachable from API Management. Configure API Management to authenticate sensor clients, enforce their authorization and forward requests with the gateway token over the protected backend connection. Rate-limit ingress according to the source's capacity.

```sh
python deploy.py --image "$IMAGE_WITH_DIGEST" --namespace "$NAMESPACE" --cosmos-url "$COSMOS_ENDPOINT" --client-id "$CLIENT_ID" --gateway "$GATEWAY" > sensors.json
kubectl apply -f sensors.json
kubectl -n "$NAMESPACE" wait --for=condition=complete job/sensor-schema --timeout=3m
kubectl -n "$NAMESPACE" rollout status deployment/sensor-process
```

The Job executes [schema.sql](schema.sql). For a future schema migration deploy a versioned Job using the schema owner. If adding Splunk, Redis or an App Service dashboard from the wider reference design, use a separate Kafka consumer group for Splunk and the PostgreSQL view for serving the dashboard or refreshing the cache. This starter verifies the three core AKS services and their data path.

## Send and read

Send UTC or offset-qualified event time, Celsius temperature (up to six decimal places) and a stable UUID from the device. A device that retries a reading must reuse its ID, timestamp and value. A successful first write returns HTTP 201, an identical retry returns 200, and a conflicting reading for the same sensor and ID returns 409.

```sh
curl --fail-with-body -X POST "$SENSOR_URL/readings" -H "Authorization: Bearer $INGEST_TOKEN" -H "Content-Type: application/json" --data '{"id":"7cfecf84-5960-4d35-a5de-3c334d5f45cc","sensorId":"press-17","eventAt":"2026-12-11T12:00:58Z","temperature":21}'
```

```sql
SELECT * FROM sensor_minute WHERE sensor_id = 'press-17' ORDER BY minute_utc;
SELECT topic, partition, next_offset FROM sensor_offsets;
SELECT topic, partition, broker_offset, reason FROM sensor_conflicts;
```

The relay can publish twice after crashing between broker acknowledgement and updating Cosmos. The projection's primary key preserves one reading per sensor and event ID. It retains conflicting or malformed broker records separately and advances their offsets in the same SQL transaction. On assignment, the consumer seeks to the database checkpoint. It commits a Kafka group offset only after the SQL commit. Monitor the oldest pending Cosmos readings, Kafka lag, checkpoint progress and conflicts. Retain Kafka data through the supported recovery horizon. A deleted or recreated topic requires separately scoped checkpoints and a deliberate rebuild from the source of record.

## Reproduce the interrupted-processing drill

With Docker, kind, kubectl and Python 3.11+, start a disposable cluster and load these images. The test accepts only a kind context, creates a unique namespace and deletes that namespace on completion. Run from this directory.

```sh
kind create cluster --name sensors --kubeconfig ./sensors.kubeconfig
docker build -t sensor-drill:local .
docker pull apache/kafka:4.1.1
docker pull postgres:17-alpine
docker pull mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest
kind load docker-image --name sensors sensor-drill:local apache/kafka:4.1.1 postgres:17-alpine mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest
python test_kubernetes.py --kubeconfig ./sensors.kubeconfig --image sensor-drill:local
python test_data_resources.py --bicep bicep
kind delete cluster --name sensors
```

The test sends actual HTTP requests, accepts a duplicate, rejects a conflicting rewrite, blocks an in-flight PostgreSQL insert and deletes the processor pod. It also requeues an acknowledged Cosmos item and delivers an out-of-order reading. After recovery it reconciles three Cosmos items, four durable Kafka offsets, three distinct PostgreSQL rows and two minute windows. A live AKS drill additionally checks workload federation, private network paths, managed database permissions, broker TLS/ACLs, and the deployed ingress policy.
