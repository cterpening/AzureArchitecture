# IBM MQ to a durable Azure inbox

This stateful Azure Logic Apps Standard workflow polls a dedicated IBM MQ queue, stores one JSON receipt per physical message in a private Blob container, reads the receipt back, sends its relative path to the Azure Storage queue `ibm-mq-ready`, and removes the matching MQ message by its message ID. Consumers receive pointers at least once and can deduplicate by queue manager, queue and message ID before acting on each receipt. Multiple messages can share a correlation ID. This pilot handles MQ text messages and preserves the decoded text, queue manager, queue, message ID and correlation ID. [Azure architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/integrate-ibm-message-queues-azure) · [IBM MQ messaging REST API](https://www.ibm.com/docs/en/ibm-mq/9.4.x?topic=api-messaging-rest)

## Prepare the endpoints

Use a dedicated VNet-integrated Logic App Standard host with a system-assigned identity, a storage account, and an RBAC-enabled Key Vault in the same resource group. The parent starter supplies the host. Give its network a DNS route and trusted HTTPS path to IBM mqweb, the Blob and Queue data endpoints and the secret's vault. Configure mqweb messaging REST v2, Basic authentication over TLS and an application user authorized to browse and get messages only on the selected queue. Use a dedicated persistent pilot queue, a single consumer, administrator-approved queue permissions and unique MQ message IDs. The workflow uses its own one-at-a-time recurrence and the producer may continue adding messages. The sample polls once a second. Choose a poll interval and retention appropriate for the expected backlog, operating cost and data sensitivity.

Place the MQ password in the named Key Vault secret through your normal credential-management process. Apply either [Terraform](terraform/inbox.tf) or [Bicep](bicep/inbox.bicep) against the named site, account and vault. The deployment creates the receipt container and notification queue and assigns the workflow identity Storage Blob Data Contributor on that container, Storage Queue Data Message Sender on `ibm-mq-ready`, and Key Vault Secrets User on the named secret. Supply the deployment principal with permission to create the container and these role assignments. The outputs give the queue URL, receipt URL and a versionless Key Vault reference string. All three role assignments, firewall permissions and private DNS must be effective before the first poll. [Standard workflow parameters](https://learn.microsoft.com/azure/logic-apps/create-parameters-workflows) · [App Service Key Vault references](https://learn.microsoft.com/azure/app-service/app-service-key-vault-references)

## Deploy and verify

Run the following in PowerShell from this directory after setting `$subscription`, `$resourceGroup`, `$siteName`, `$mqOrigin`, `$queueManager`, `$queueName`, `$mqUser`, `$credentialReference` `$queueUrl` and `$inboxUrl`. Use the bare HTTPS mqweb origin with no trailing slash. Pass the literal Key Vault reference from the infrastructure output for `$credentialReference`. The Python packager creates a fresh ZIP and checks that each workflow parameter resolves from an app setting. ZIP deployment replaces the dedicated host's workflow package. [Logic App ZIP deployment](https://learn.microsoft.com/cli/azure/logicapp/deployment/source#az-logicapp-deployment-source-config-zip)

```powershell
az webapp config appsettings set --subscription $subscription -g $resourceGroup -n $siteName --settings "IBM_MQ_ORIGIN=$mqOrigin" "IBM_MQ_QUEUE_MANAGER=$queueManager" "IBM_MQ_QUEUE=$queueName" "IBM_MQ_USER=$mqUser" "IBM_MQ_PASSWORD=$credentialReference" "IBM_MQ_READY_QUEUE_URL=$queueUrl" "IBM_MQ_INBOX_URL=$inboxUrl" --output none
python package_workflow.py mq-inbox.zip
az logicapp deployment source config-zip --subscription $subscription -g $resourceGroup -n $siteName --src mq-inbox.zip --output none
```

Send two disposable text messages with a common correlation ID. Confirm two distinct receipts under `ibm-mq-receipts/<queue-manager>/<queue>/<message-id>.json` and two corresponding notifications in Azure Queue Storage. Confirm the IBM MQ queue is empty. A disconnect after sending a notification can produce another pointer to the same receipt. The workflow conditionally creates each receipt and reads it back to compare its contents. A replay can acknowledge a matching receipt. A mismatched receipt leaves the message on the queue and reports `ReceiptCollision`. Investigate before resuming consumption. Configure alerts on failed workflow runs and queue depth. Use the tenant's retention or immutability policy if receipts must remain available after delivery.

## Local proof

Use a Linux Docker engine with access to IBM's MQ Developer and Microsoft's Azurite images. The drill explicitly accepts the IBM MQ Developer license in a disposable container. Install `requests`, `azure-storage-blob` and `azure-storage-queue` in a Python environment and run `python tests/drill.py`. It executes the checked-in workflow actions against the MQ messaging API and the Blob and Queue REST APIs, restarts the queue manager after an injected failure between archival and acknowledgment, and exercises empty queue, repeat delivery, colliding receipt and two messages sharing a correlation ID. The HTTP adapter supplies ephemeral scoped SAS tokens and accepts only the disposable MQ container's loopback certificate. The workflow deployed to Azure uses managed identity for storage and platform TLS validation. Validate those paths, the managed workflow runtime, licensed queue permissions, certificate trust and throughput in the target tenant. Run `terraform test` from `terraform/` after initialization and `python tests/bicep_inbox.py` with Bicep on PATH for local infrastructure checks.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
