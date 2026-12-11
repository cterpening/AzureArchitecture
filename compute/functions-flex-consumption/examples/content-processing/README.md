# Image classification on Azure

A private `content-input` container receives PNG and JPEG product images up to 8 MiB. Event Grid sends BlobCreated events from that container to the `content-events` queue. A Python Flex Consumption function submits the bytes to a custom Content Understanding analyzer. Cosmos DB for NoSQL indexes the source identity, category, caption and normalized visual tags. The partition key and item ID are a hash of the storage account ID, container, blob name and ETag. [Azure reference architecture](https://learn.microsoft.com/azure/architecture/ai-ml/idea/intelligent-apps-image-processing)

## Deploy

1. Choose a dedicated starter host and storage account name through the workload and environment parameters. Use a separate host for the .NET Software Carbon Intensity example. This profile targets Azure public cloud. Select a region that supports Flex Consumption, serverless Cosmos DB and your Foundry model deployments.
2. Supply an existing Foundry resource in the starter's resource group, with a matching custom subdomain. If provisioning that group with Terraform, import the existing group into the starter state. Configure the Foundry account's Content Understanding model defaults, including a supported completion deployment for the model named in [the image analyzer](product-image-v1.json). Register this analyzer with an authorized deployment identity and wait for its build to succeed. [Model setup and analyzer creation](https://learn.microsoft.com/azure/ai-services/content-understanding/tutorial/create-custom-analyzer)

   ```powershell
   $endpoint = 'https://YOUR-FOUNDRY.cognitiveservices.azure.com'
   az rest --method put --resource https://cognitiveservices.azure.com --url "$endpoint/contentunderstanding/analyzers/product-image-v1?api-version=2025-11-01" --body '@product-image-v1.json'
   az rest --method get --resource https://cognitiveservices.azure.com --url "$endpoint/contentunderstanding/analyzers/product-image-v1?api-version=2025-11-01"
   ```

3. Set `content_foundry_account` in Terraform or `contentFoundryAccount` in Bicep to that account's custom subdomain name. The native and AVM variants configure a Python 3.12 host, storage queue and input container, Event Grid system topic and subscription, and a serverless Cosmos account with a `content/catalog` container. The deployer needs resource creation, Azure role assignment, and Cosmos SQL role assignment permissions. Event Grid receives Queue Data Message Sender on the processing queue. The host identity uses its Blob Storage access, Queue Data Contributor, Cognitive Services User on Foundry, and Cosmos data contributor scoped to the catalog.
4. Publish from the [app directory](app/) with Azure Functions Core Tools v4 and remote build. Give the uploading identity Blob Data Contributor on the input container. After role propagation, upload an image and inspect the resulting catalog record. Confirm the source ETag, category, tags and caption in your tenant.

   ```powershell
   func azure functionapp publish YOUR-FUNCTION-APP --python --build remote
   az storage blob upload --auth-mode login --account-name YOURSTORAGE --container-name content-input --name products/mug.png --file mug.png --content-type image/png
   ```

## Recovery

The worker downloads using the event's ETag. It records a replaced or deleted source as `superseded` and rejects invalid content before analysis. A successful submission saves the operation ID before polling. Retryable errors cause queue redelivery, and a terminal service failure allows resubmission of the same revision. Concurrent workers use Cosmos ETag preconditions. Replays of a completed revision return the same record. A crash between submission and its checkpoint, or simultaneous first deliveries, can incur an extra analysis call. After 12 unsuccessful deliveries the Functions queue extension moves the event to `content-events-poison`. Resolve the underlying failure, then copy the original event JSON back to `content-events`.

## Local checks

Run the Terraform tests in each variant and `python tests/validate.py --bicep PATH_TO_BICEP` from this directory. To exercise the application locally, start the following loopback-only emulators, install `app/requirements.txt` plus `azure-storage-queue`, and run `python tests/test_images.py -v`. The test uploads a generated PNG, delivers events through Queue Storage, injects a transient HTTP error from a local Foundry fixture, and verifies the recovered record in Cosmos. The named containers can be stopped after the tests.

```sh
docker run --rm -d --name content-test-storage -p 127.0.0.1:18100:10000 -p 127.0.0.1:18101:10001 mcr.microsoft.com/azure-storage/azurite:3.35.0 azurite --blobHost 0.0.0.0 --queueHost 0.0.0.0 --skipApiVersionCheck
docker run --rm -d --name content-test-cosmos -p 127.0.0.1:18082:8081 mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest --protocol http
python -m pip install -r app/requirements.txt azure-storage-queue
python tests/test_images.py -v
docker stop content-test-cosmos content-test-storage
```
