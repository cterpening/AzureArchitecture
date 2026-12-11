# Retail inventory from Service Bus to Fabric

Inventory systems publish UTF-8 JSON movements to the `retail-events` Service Bus topic. A dedicated `fabric-inventory` subscription feeds a native Fabric Eventstream Service Bus source, the default stream and an Eventhouse raw table. Exact redeliveries remain available for investigation. The serving function counts a stable business ID once and excludes IDs whose valid payloads conflict. The per-store result measures net change over the retained history. [Reference architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/analytics-service-bus)

## Deploy and connect

1. Deploy one of the four starter variants with Fabric capacity administrators set. For Terraform and AVM Terraform, supply `retail_service_bus = { namespace_name = "sb-your-unique-name", producer_id = "<principal-object-guid>" }`. For Bicep or AVM Bicep, use `param retailServiceBus = { namespaceName: 'sb-your-unique-name', producerId: '<principal-object-guid>' }`. Pick a globally unique namespace and a managed identity or service principal that will send the movements. This provisions a Standard namespace, topic, subscription, topic-level Azure Service Bus Data Sender grant and the dedicated `fabric-listen` namespace SAS policy with Listen rights. Keep this namespace dedicated to this source. Terraform state contains SAS keys and requires access controls.
2. Assign a Fabric workspace to the capacity. In that workspace create an Eventhouse with a KQL database. Copy its query URI, database name and Eventhouse item ID. Install the table and function with the commands below using a database admin. Fabric workspace access and database privileges are separate from Service Bus permissions.
3. In the same workspace, create an Eventstream and add an **Azure Service Bus** source. Create a shared access key connection for `<namespace>.servicebus.windows.net` using the `fabric-listen` policy name and its current key from Azure. Record the Fabric connection ID. Select **Topic**, enter `retail-events` and subscription `fabric-inventory`. Use the public connection for this starter's default network. Organizations using a private namespace need Fabric workspace network injection, DNS and routing to the broker. Store the key in the Fabric connection and update the connection when rotating the key. Microsoft documents this source's Git integration and deployment pipeline limitations, so register the connector in each target workspace. [Native connector setup and limitations](https://learn.microsoft.com/en-us/fabric/real-time-intelligence/event-streams/add-source-azure-service-bus)
4. Connect the default stream to an **Eventhouse** destination using **Event processing before ingestion**, the target Eventhouse/database and existing table `RetailInventoryRaw`. Select JSON, map the five same-named fields to the table schema below, and publish. Send a sample movement for schema inference if prompted. The body carries the stable ID across the connector. Reserve the subscription exclusively for Fabric, since competing receivers divide deliveries. Monitor broker backlog/dead-letter counts and Eventstream source/destination health. [Eventhouse destination](https://learn.microsoft.com/en-us/fabric/real-time-intelligence/event-streams/add-destination-kql-database)
5. Run `prove` using a principal with the topic sender role, read access to the Eventstream topology and KQL database query rights. Specify the connection ID verified in the Fabric workspace. The probe checks the published route, sends two copies of one generated movement, then waits for at least two raw deliveries and exactly one effective movement of seven units. It leaves a traceable `replay-drill` store row with a unique SKU. [Topology API and permissions](https://learn.microsoft.com/en-us/rest/api/fabric/eventstream/topology/get-eventstream-topology)

Run in this directory with Python 3.11 or later and the appropriate Azure credentials.

```sh
python -m pip install -r requirements.txt
python inventory.py --cluster "$KUSTO_URI" --database "$DB" schema
python inventory.py --cluster "$KUSTO_URI" --database "$DB" prove --workspace "$WORKSPACE" --eventstream "$EVENTSTREAM" --eventhouse "$EVENTHOUSE" --connection "$CONNECTION" --namespace "$SB_HOST"
```

## Event identity and stock movement

The sender creates `EventId` once when recording the business transaction and uses it for both the JSON field and AMQP MessageId on every retry. Two different sales of the same item have distinct IDs. Broker duplicate detection is disabled for this example so replay handling remains observable. Movements can arrive out of order. Corrections require a new event ID and an explicit compensating delta.

```json
{"EventId":"6d91d588-8c6d-46ab-8f0c-00c5cf608a9c","StoreId":"store-22","Sku":"shirt","Delta":-2,"OccurredAt":"2026-12-11T16:00:00Z"}
```

```kusto
RetailEffective()
| where StoreId != "replay-drill"
| summarize Movements=count(), NetUnits=sum(Delta) by StoreId, Sku
```

Find conflicting copies for upstream reconciliation. Compare them against the raw source of record before issuing a correction. Configure raw retention to cover the full reconciliation and replay horizon.

```kusto
RetailInventoryRaw
| distinct EventId, StoreId, Sku, Delta, OccurredAt
| summarize Variants=count() by EventId
| where Variants > 1
```

## Reproduce locally

Install [AlmostServiceBus.Tool](https://www.nuget.org/packages/AlmostServiceBus.Tool/0.8.2) 0.8.2 with .NET 10. Start Microsoft's [Kusto emulator](https://learn.microsoft.com/en-us/azure/data-explorer/kusto-emulator-install) on a disposable loopback port. Once Kusto is answering queries, run the following commands. The test starts an isolated AMQP broker, creates the topic/subscription, sends five real messages, abandons one after persisting it, and runs the deployed KQL against six raw deliveries. It asserts two effective movements and a net change of +5. A test receiver performs the source-to-table delivery locally. Native Fabric connector authentication, hosted routing and latency require the workspace probe above.

```sh
python test_replay.py --kusto-port 18080 --emulator almost-servicebus
python test_infrastructure.py --bicep bicep
```
