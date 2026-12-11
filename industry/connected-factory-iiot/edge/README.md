# OPC UA edge telemetry

A read-only gateway polls configured OPC UA nodes over a signed and encrypted channel. Every numeric reading carries its asset, namespace URI, node identifier, engineering unit and OPC UA source timestamp. A SQLite outbox on the gateway disk persists each reading before publishing it to the starter's Standard Event Hubs namespace over Kafka with Microsoft Entra authentication. The archive worker writes one JSON blob per source event and commits its Kafka offset after storage acknowledges the write. [Microsoft OPC UA reference architecture](https://learn.microsoft.com/azure/architecture/guide/iot/iot-industrial-solution-architecture) · [Event Hubs Kafka support](https://learn.microsoft.com/azure/event-hubs/azure-event-hubs-kafka-overview)

## Deploy

1. Prepare distinct Entra service principals or workload identities for the gateway and archiver. Set `edgeTelemetry` in Bicep using [cloud.example.json](cloud.example.json), or set `edge_telemetry` in Terraform using the equivalent snake_case keys in [edge-telemetry.tf](../terraform/edge-telemetry.tf). The starter grants send and receive access to `iot-events` and grants the archiver write access to the private `edge-measurements` container.
2. To deploy the cloud worker, build [the image](Dockerfile), publish it to your ACR and replace the placeholder image digest in the profile. Supply an existing Container Apps environment and its registry-pull identity with AcrPull access. Use that identity's principal ID as the archiver ID and its client ID for token selection. The Container App runs one continuous replica with no ingress. For an existing archiver host, omit the optional `cloudArchiver` object and run `python telemetry.py archive config.json` on that host with the receiver identity.
3. On the edge host, copy [config.example.json](config.example.json), register its certificate with your OPC UA server, and mount the client certificate, private key and approved server certificate. Grant this application read access to the listed nodes. Resolve node namespaces by URI so a changed numeric namespace index after a server restart still identifies the same node. Set the engineering units to match your plant tag catalog. Use a persistent, writable spool volume when running the gateway in a container.
4. Run `python telemetry.py edge config.json`, or invoke the same `edge` and config arguments against the published container. The host needs outbound Kafka/TLS connectivity to the namespace on port 9093 and a configured Azure identity. Validate plant certificate trust, namespace URIs, RBAC propagation and measurement units using a representative device. The code supplies a standalone OPC UA gateway for the collection and analytics path. The wider reference architecture also covers Azure IoT Operations deployment, device registry, visualization and manufacturing workflows.

## Recovery and measurement semantics

Each SQLite commit records the source sample and advances the per-node cursor together. One sender drains the local sequence in order and uses the asset as the Event Hubs partition key. Repeated polls of an unchanged source timestamp and value do not create new samples. A crash after the broker confirms delivery and before local acknowledgement can replay a message. The cloud writer uses a deterministic hash of asset, namespace, identifier and timestamp, verifies an existing record on duplicate, and then commits its offset. Provision sufficient disk for the expected cloud outage and a single active gateway per configured asset.

Readings continue to accumulate while the cloud is unavailable. A disconnected OPC UA source supplies no new observations to a polling client. Retaining every transition during a plant connection outage requires a source historian or subscription with appropriate retention.

## Verify

From the starter, run the Terraform plans and Bicep contract tests, then start the local Apache Kafka and Azurite services and exercise the signed OPC UA flow.

```sh
docker compose -f edge/compose.test.yaml up -d
python -m pip install -r edge/requirements.txt
python edge/tests/test_reconnect.py -v
python edge/tests/validate.py --bicep PATH_TO_BICEP
docker compose -f edge/compose.test.yaml down
```

The test collects three press temperatures while Kafka publication fails, restarts the disk-backed outbox after an acknowledged transfer, and confirms four broker deliveries become three ordered measurements in Blob Storage. Local Kafka validates the wire protocol. An Azure deployment is needed to validate Event Hubs OAuth, the managed cloud worker and the actual plant trust configuration.
