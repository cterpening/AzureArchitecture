# Classify a multi-document PDF or TIFF

The Service Bus trigger starts a Durable Functions orchestration for one blob and its exact ETag. An activity reads the file, submits it to a trained Azure Document Intelligence classifier with automatic splitting, and returns an operation ID. Durable timers allow the host to release the worker between polls. A second activity validates the returned page assignments and creates one Cosmos DB manifest. Each embedded document has a type, a confidence score and the original page numbers. Confidence below 0.8 sets the route to `review`. Consumers can query that route for human review. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/automate-document-classification-durable-functions) · [Classification REST contract](https://learn.microsoft.com/en-us/rest/api/aiservices/document-classifiers/classify-document)

## Prepare a dedicated environment

Both implementations use the starter’s Python 3.11 Linux Consumption host. They add a private `incoming-documents` blob container, a Standard Service Bus namespace with a `classify` queue, an S0 Document Intelligence account and a serverless Cosmos DB account with the `documents/manifests` container. The function’s system identity gets blob read on the input container, queue receive, a Cognitive Services User grant and Cosmos data contributor access scoped to the manifest container. The original Functions host continues to use the storage account key for its Durable state. Service endpoints are public in this variant. Select a separate host and state for dedicated processing if another application already uses this starter. Publishing a Functions package replaces the functions on the target host.

1. Choose Azure public cloud, an approved region, and a short, globally unique lowercase alphanumeric workload name. Verify availability of Linux Consumption, serverless Cosmos DB and S0 custom classification in that region. The enabled profile uses the same generated account name across three separate services. Budget for classification requests, Service Bus Standard, Functions, storage, Cosmos request units, and telemetry. The baseline stays available with the classifier parameter omitted. Linux Consumption is scheduled to retire September 30, 2028. Plan migration to a supported host before retirement. [Functions hosting lifecycle](https://learn.microsoft.com/en-us/azure/azure-functions/functions-versions)
2. Copy the [Terraform profile](../../terraform/classification.tfvars.example) or [Bicep profile](../../bicep/classification-example.bicepparam) and change the workload name and classifier ID. From the starter root, preview with `terraform -chdir=terraform plan -var-file=../classification.local.tfvars` after initialization or `az deployment group what-if --resource-group <group> --parameters bicep/classification.local.bicepparam`. Deploy the reviewed configuration using its original owner and state. Terraform creates its resource group. Bicep targets an existing group.
3. Train or copy a custom classifier with the exact configured ID into the provisioned Document Intelligence account. Choose a distinct model ID for each trained release. Check the service’s data and labeling requirements before allocating training resources. Build confidence thresholds with representative, approved documents. [Custom classifier training](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/train/custom-classifier)
4. From this directory, publish the Python app with Azure Functions Core Tools v4 using `func azure functionapp publish <function-name> --build remote`. Verify the two activities, orchestration and queue trigger in the function list. Allow time for the scoped identity grants to propagate. The ingestion caller needs Storage Blob Data Contributor on the input container and Azure Service Bus Data Sender on the queue. The templates leave the selection of the submitting principal to the deployment owner.
5. Create and activate a Python 3.11 environment, install `requirements-client.txt`, sign in as the authorized caller, and run the submission command. On a dedicated test collection, use a known multipage packet containing at least two labeled document types.

```shell
python -m pip install -r requirements-client.txt
python submit.py ./packet.pdf --storage-account <storage-name> --namespace <service-bus-name>
```

The client uses a content-derived filename and sends only the filename and ETag to the queue. Re-running the command after a failed enqueue reuses identical source bytes. The worker accepts flat PDF and TIFF filenames of up to 8 MiB per file. The ETag check detects overwritten blobs before classification. Activities keep file bytes and the full service response out of the Durable history. Blob filenames, ETags and the classifier ID are present in that history. The manifest contains source identifiers, classification labels, scores, page numbers and review routes. Set retention for the inbox, metadata, Durable history and telemetry according to the data owner’s requirements.

## Verify a result and recover a run

In a client authorized to read the `documents/manifests` container, locate the manifest for the submitted filename, ETag and classifier ID. Check type, confidence and page allocation against the labeled packet. Submit the same file again. The same source and model resolve to the same manifest ID. Verify that there is still one result. This starter records the metadata for downstream consumers. OCR content extraction, vector indexing, the upload web UI and cited agent chat are further stages described by Microsoft.

```sql
SELECT c.id, c.etag, c.classifier, c.documents
FROM c WHERE c.blob = @submittedFilename
```

Service Bus redelivery may create another orchestration. Each activity has up to three attempts, and polling is bounded to one hour. When two workers complete the same source, a Cosmos conditional create preserves the first committed classification. A retry after an accepted service call or simultaneous submission can incur additional Document Intelligence charges. Failed orchestrations and dead-lettered ingress messages are distinct signals. Inspect both, fix the model, access, input or service issue, and resubmit the immutable file. To reclassify an existing source with a changed model, publish a distinct model ID in the app settings and keep both manifests. Avoid changes to the orchestrator function signature while existing instances are running.

For dedicated teardown, drain the queue, inspect unfinished instances and retain required inputs and manifests. Preview and destroy the dedicated Terraform state or delete the dedicated Bicep test resource group. Before clearing the classifier option on an existing deployment, account for Terraform’s removal of the optional storage container and services. Incremental Bicep needs explicit removal of retired resources. Document Intelligence training artifacts and Cosmos data require their own backup decisions.

## Local checks

From the starter root run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, `terraform -chdir=terraform test` and `python bicep/tests/validate.py --bicep bicep`. The suites check the default and enabled deployments, the identity grants and an invalid classifier identifier. From this example, install the client dependencies and run the following with Node.js and Azurite available.

```shell
python -m unittest discover -s tests -v
python tests/check_local.py --azurite-blob-js <path-to-azurite>/dist/src/blob/main.js
```

The second command starts an isolated loopback Blob emulator and runs all seven tests, including upload reuse and rejection after a source change. The HTTP classifier fixture checks the actual request body, token scope, polling URL and split options. Durable binding registration, timer/retry decisions, low-confidence routing, range validation, duplicate manifest handling and the queue starter are checked locally. Real classifier accuracy, Service Bus delivery, Cosmos authorization and cloud throughput still need a target-environment trial.
