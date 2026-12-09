# Azure OpenAI chat baseline in Bicep

`main.bicep` deploys at subscription scope. The original `parameters.example.json` creates only the tagged resource group `rg-openai-chat-dev`. The separate `workload.bicepparam` enables the chat workload and its private network. Set the project, environment, location and tags before using either file.

## Preview the deployment

Run these commands from this directory. The first preview uses the original sample. The second includes billable resources.

```powershell
az deployment sub what-if --location eastus --template-file main.bicep --parameters '@parameters.example.json'
az deployment sub what-if --location eastus --parameters workload.bicepparam
```

The workload needs permission to create a resource group, deploy its Azure resources and assign roles. Check regional **Standard** model/version availability and subscription quota for both deployments. The sample retains `gpt-4o` version `2024-11-20` and `text-embedding-3-large` version `1`, with independently configurable deployment aliases and capacities. The Flask client calls the chat alias. [Model inventory and regional checks](../../MODEL_INVENTORY.md)

| Component | Workload behavior |
| --- | --- |
| Application | Linux App Service on a dedicated plan, Python 3.11, Gunicorn, an HTTPS `/health` route and a system-assigned identity. |
| Search and chat history | Microsoft Entra-only Azure AI Search, serverless Cosmos DB for NoSQL, and the `ChatHistory` database. The `sessions` container partitions on `/userId`, `messages` partitions on `/sessionId`, and both expire items after 30 days. |
| Storage and secrets | Three private blob containers for input documents, processed files and embeddings, with shared keys disabled. Key Vault uses Azure RBAC and purge protection. |
| Access | The app identity receives Cognitive Services OpenAI User, Search Index Data Reader and the native Cosmos DB Built-in Data Contributor role on `ChatHistory`. Search receives Blob Data Reader on storage and OpenAI User for integrations configured by the operator. |
| Monitoring | `enableMonitoring` creates Log Analytics, Application Insights, a connection string app setting and App Service, Search, OpenAI, Cosmos DB, Key Vault and Blob Storage diagnostics. `logRetentionDays` controls workspace retention. |
| Content Safety | `enableContentSafety` provisions the account, grants the app identity access and publishes the endpoint. The example Flask code needs an application integration to apply moderation. |

The dedicated App Service plan and Search capacity accrue charges while provisioned. Model usage, Cosmos requests and backups, storage, monitoring and private endpoints can add charges. Setting `deployWorkload` back to `false` on an incremental deployment keeps resources already provisioned. For a disposable environment, verify the group contains only test resources before deleting it. Key Vault purge protection persists through its soft-delete retention period.

## Reach the application

The private sample uses Azure public-cloud DNS zones and creates a new VNet with two `/26` subnets. Supply a private IPv4 prefix of `/25` or larger that fits your network. One subnet integrates outbound App Service traffic to private addresses. Public dependency traffic uses normal App Service egress. The other hosts private endpoints for the app, Search, Cosmos DB, OpenAI, Blob Storage and Key Vault, plus Content Safety when enabled. Public access to these services is disabled. Connect the release agent and clients to the VNet with routing and DNS resolution for the private zones, including the app's SCM hostname. Allow the outbound connectivity needed for dependencies and telemetry on the chosen network. [App Service private endpoints](https://learn.microsoft.com/en-us/azure/app-service/overview-private-endpoint)

For a public test environment, set `enablePrivateEndpoints` to `false`. `allowedIpAddresses` controls both app and SCM ingress. Its default empty list denies all public callers. Set it to trusted caller and release-agent CIDRs and use `allowedOrigins` to restrict browser origins when appropriate. The Flask demo accepts a caller-supplied user ID. Keep access limited to trusted testers until the application authenticates users and binds their histories to their verified identities. [App Service access restrictions](https://learn.microsoft.com/en-us/azure/app-service/overview-access-restrictions)

## Publish documents and release Flask

1. From a host with access to Search, create the `documents` index and upload a representative document. The identity doing this needs **Search Service Contributor** for the schema and **Search Index Data Contributor** for the upload. The app identity has read access. The checked-in schema contains the four fields the Flask text query selects. The embedding deployment is available for a separate vector indexing workflow. To use a Search-managed indexer against private storage or models, configure the indexer and its approved outbound shared private links. [Search data-plane roles](https://learn.microsoft.com/en-us/azure/search/search-security-rbac)

   ```powershell
   $rg = 'rg-openai-chat-dev'
   $search = az search service list --resource-group $rg --query '[0].name' -o tsv
   $base = "https://$search.search.windows.net/indexes/documents"
   az rest --method put --resource https://search.azure.com --url "${base}?api-version=2024-07-01" --headers 'Content-Type=application/json' --body '@documents.index.json'
   $payload = @{ value = @(@{ '@search.action'='mergeOrUpload'; id='intro'; title='Chat baseline'; content='The chat baseline stores its history in Azure Cosmos DB.'; url='https://learn.microsoft.com/azure/cosmos-db/' }) }
   $file = New-TemporaryFile
   $payload | ConvertTo-Json -Depth 4 | Set-Content $file.FullName -Encoding utf8
   az rest --method post --resource https://search.azure.com --url "${base}/docs/index?api-version=2024-07-01" --headers 'Content-Type=application/json' --body "@$($file.FullName)"
   Remove-Item -LiteralPath $file.FullName
   ```

2. From the trusted release network, package the [Flask example](../examples/README.md) with `app.py`, `requirements.txt` and `templates/` at the ZIP root. Publish it after the roles have propagated. App Service runs its Python build during deployment. The sample below assumes the dedicated starter resource group contains one web app.

   ```powershell
   $app = az webapp list --resource-group $rg --query '[0].name' -o tsv
   $zip = Join-Path ([System.IO.Path]::GetTempPath()) "chat-$([guid]::NewGuid()).zip"
   Compress-Archive -Path ../examples/app.py, ../examples/requirements.txt, ../examples/templates -DestinationPath $zip
   az webapp deploy --resource-group $rg --name $app --type zip --src-path $zip
   Remove-Item -LiteralPath $zip
   ```

3. From an allowed client, open `https://<appHostname>/health`, then send a chat message that mentions your indexed document. Verify the source and send a follow-up in the same session. Check the session and message records in Cosmos DB to confirm persistence. A successful health check alone covers only the web process.

## Check locally

```powershell
bicep build main.bicep --stdout | Out-Null
python tests/validate.py --bicep bicep
```

The tests use Bicep CLI `snapshot` with a synthetic subscription ID. They evaluate the original resource-group sample, the private workload and public/private configuration variants. They check model aliases, app settings, Search and Cosmos roles, endpoints, DNS, monitoring and public ingress. Runtime checks for live identity propagation, regional quota, DNS, application release and inference require an Azure deployment.
