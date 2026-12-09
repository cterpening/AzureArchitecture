# Transactional outbox for contacts

A producer commits a contact and its event in one Cosmos DB transactional batch. A change-feed Function delivers each event to a Service Bus topic. A session-aware subscription Function applies it to a durable contact view. The authenticated command-line producer supports contact creation and name changes. Microsoft’s reference sample also implements a REST API and email and company updates. [Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/databases/guide/transactional-out-box-cosmos) · [Microsoft sample](https://github.com/Azure-Samples/transactional-outbox-pattern)

| Stage | What happens |
|---|---|
| Command | Supply the contact ID and expected version, starting at zero. A single `execute_item_batch` call writes the contact and an immutable event in the same `/contactId` partition. An update uses the contact ETag. Reissuing the same committed version and name returns its event while retained. Competing commands for the same version produce a conflict. |
| Relay | The Function reads the latest-version feed from the beginning using a dedicated lease container. It sends each event in feed order, awaits the send and rethrows failures under an unlimited exponential retry policy. A crash after send can repeat a whole batch. The AMQP message ID is `<contactId>:<version>` and its session ID is the contact ID. |
| Subscription | A session serializes delivery for each contact. After the ten-minute broker duplicate window, redelivery remains possible. The consumer’s durable projection applies only the next version using create or conditional ETag replacement. A duplicate already applied leaves the view alone. A missing version fails delivery. An exception or lost lock after the update can safely replay that update. |
| Recovery limits | Outbox event TTL is 30 days. Contact state, leases and views have no application expiry. Topic and subscription messages live for 14 days. Expired messages and messages reaching the delivery limit of ten go to the subscription dead-letter queue. Deleted or expired outbox records cannot be recovered from the latest-version feed. |

## Preview and use

Work in a dedicated Azure resource group with a globally unique Cosmos account name in a region offering the configured services. Terraform creates the group. Bicep targets an existing group. Supply an existing producer’s Entra **object ID**. The deployment principal needs resource creation, Azure role assignment and Cosmos native data-role assignment permissions. The worker and command use Entra access. The base Cosmos starter exposes a sensitive primary-key output to Terraform state, so restrict access to the state. The outbox uses public Azure service endpoints in the commercial cloud.

The base deployment creates the serverless account, database and `items` container. Both languages add the outbox when a producer object ID is supplied. Terraform also enables the existing Cosmos workspace and diagnostics by default. Bicep deploys the base without that workspace. Preview one implementation per resource group. [Terraform entry](terraform/outbox.tf) · [Base inputs](terraform/terraform.tfvars.example) · [Bicep entry](bicep/main.bicep) · [Example Bicep inputs](bicep/outbox.bicepparam)

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=terraform.tfvars.example -var="outbox_producer_object_id=$PRODUCER_OBJECT_ID"
# Bicep alternative, after editing the example workload and producer ID
az deployment group what-if --resource-group "$RESOURCE_GROUP" --parameters bicep/outbox.bicepparam
```

After deploying the chosen template, publish the contents of [outbox/app](outbox/app) with Functions Core Tools v4. Use the Terraform `outbox_worker_name` or Bicep `outboxWorkerName` output for `FUNCTION_APP`. Wait for data-role propagation before issuing commands. For the producer, sign in as the assigned user or configure a corresponding workload identity recognized by `DefaultAzureCredential`. Set `COSMOS_ENDPOINT` and `DATABASE` to the account endpoint and SQL database name from the deployment outputs. The command does not require Service Bus access.

```bash
cd outbox/app
func azure functionapp publish "$FUNCTION_APP" --python --build remote
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python contact.py set-name sample-contact 0 "Original name"
python contact.py set-name sample-contact 1 "Updated name"
```

The worker’s system-assigned identity reads the source container and writes only leases and views through Cosmos native data roles. Azure RBAC grants it sender at the topic, receiver at the subscription and Storage Blob Data Owner on its dedicated host account. The producer receives Cosmos Data Contributor only on the source container. Service Bus and host Storage shared keys are disabled. An operator running repair needs source reader and view contributor; the base producer grant alone cannot repair a view.

## Recover an interrupted flow

Check worker logs, Cosmos throttling, lease progress, topic delivery counts and the subscription dead-letter queue. If publishing is blocked, restore sender access or service health before the oldest unprocessed event reaches 30 days. Malformed change records block processing of their feed range until repaired. A fresh lease container would replay retained events from its beginning and can repeat messages across all contacts.

For a view with a missing version, confirm the affected contact’s current view version, then read the retained source events from the next version through the desired version. The repair command calls the same conditional projection code directly and bypasses the broker’s duplicate window. Retry the original dead-lettered delivery after inspecting the resulting view and completing any required downstream recovery. Repair affects only this sample’s projection. If the source history expired, a separately retained backup or audit copy is needed to reconstruct the missing history.

```bash
python contact.py repair-view sample-contact 1 2
```

## Costs and cleanup

The S1 Linux App Service plan and Standard Service Bus namespace accrue charges while provisioned. Cosmos serverless requests and storage, host Storage transactions, network traffic and optional log ingestion also contribute. A retry backlog increases data and execution work. Choose an approved region and estimate against its current rates. [Cosmos DB pricing](https://azure.microsoft.com/pricing/details/cosmos-db/) · [App Service pricing](https://azure.microsoft.com/pricing/details/app-service/linux/) · [Service Bus pricing](https://azure.microsoft.com/pricing/details/service-bus/)

Before teardown, stop producers, drain the topic and save any required documents, dead letters and Terraform state. For Terraform use `terraform -chdir=terraform plan -destroy` and `terraform -chdir=terraform destroy` with the same inputs. For Bicep, delete the dedicated test resource group. An incremental redeployment with an empty producer object ID leaves previously created Azure resources present.

## Local verification

Run these commands from the starter directory with Terraform 1.7 or later, Bicep CLI with `snapshot`, Docker and Python. Install [the app requirements](outbox/app/requirements.txt) in a local virtual environment. The five emulator tests create and clean up a unique database. Bind the emulator to loopback. The four remaining tests exercise validation, AMQP message construction, retry behavior and trigger registration.

```bash
terraform -chdir=terraform init -backend=false && terraform -chdir=terraform validate && terraform -chdir=terraform test
python bicep/tests/validate.py
docker run --rm -d --name contact-outbox-test -p 127.0.0.1:57881:8081 mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest
# Once the gateway responds at http://127.0.0.1:57881/
OUTBOX_EMULATOR_PORT=57881 python -m unittest discover -s outbox/tests -v
docker stop contact-outbox-test
```

The December 9 local run used Terraform 1.13.5, AzureRM 3.117.1, Bicep 0.49.2 and Python 3.13 with Cosmos SDK 4.17.1 and Service Bus SDK 7.15.0. A real loopback Cosmos emulator exercised rollback, conflicting transactions, change-feed reads and durable projection writes. A test sender captured the SDK’s AMQP message objects and simulated a lost acknowledgment. Live Service Bus settlement, Functions host checkpointing, Azure role propagation and regional limits remain deployment checks. [Cosmos emulator feature support](https://learn.microsoft.com/en-us/azure/cosmos-db/emulator-linux) · [Service Bus duplicate detection](https://learn.microsoft.com/en-us/azure/service-bus-messaging/duplicate-detection)
