# Generate a grounded Word brief

An authorized caller supplies a brief. The Flask API retrieves up to five indexed passages from Azure AI Search. Azure OpenAI returns a JSON title and sections with citations. The API verifies each citation against the text it actually supplied, renders the accepted response as a Word document, and persists it in the private `generated-documents` blob container before returning it to the caller. [Microsoft's document generation architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/generate-documents-from-your-data) · [Export implementation](examples/word_export.py)

## Enable export

1. Prepare the baseline chat infrastructure and populate its `documents` Search index with `id`, `title` and `content` fields. The chat UI also uses `url`. Export reads the indexed text directly. Each authorized export caller must have permission to read the entire indexed corpus. If sources have different access policies, add security trimming based on the verified caller before using such an index.
2. Register a single-tenant Microsoft Entra API that accepts v2 access tokens, uses the application ID URI `api://<client-id>` and exposes the app role `Documents.Generate`. Assign that role to the intended caller. For a user-operated CLI, configure the API's delegated permission and grant/preauthorize it for the sign-in client as needed. For unattended runs, assign the app role to the client service principal. The registration's client ID is the token audience. [Entra application roles](https://learn.microsoft.com/entra/identity-platform/howto-add-app-roles-in-apps)
3. For Terraform, set `document_export_audience` to the client ID and review `terraform -chdir=terraform plan`. For Bicep, add `param documentExportAudience = '<client-id>'` to a copy of the [workload parameters](bicep/workload.bicepparam) with `deployWorkload = true` and preview it using the [Bicep deployment guide](bicep/README.md). Both entry points leave export disabled when the audience is empty. Network and monitoring settings continue to follow the baseline.
4. Deploy the Flask files in [examples](examples/) with the updated [requirements](examples/requirements.txt). Bicep grants the web identity Storage Blob Data Contributor on the output container. Terraform uses the baseline identity's existing account-level Storage Blob Data Contributor grant. Supply your deployer access to the blob endpoint when Terraform operates in private mode. The application uses the blob endpoint from the template and signs requests with its Entra credential.

To disable export for an existing deployment, review the plan first. Terraform can plan deletion of the container and its files. Preserve required documents before applying. Incremental Bicep deployments can leave the existing container and role assignment behind after removing the app settings. Apply the workload's retention and deletion policy to cached exports and retained blob versions.

## Download a document

Run from `examples/` in a Python 3.11 environment with the requirements installed. Authenticate as the caller with the assigned role. The CLI uses `DefaultAzureCredential` to acquire the access token and posts the brief over HTTPS. Private deployments require network access to the App Service private endpoint.

```sh
python export_document.py --host <app-hostname> --audience <client-id> --brief "Summarize the indexed returns policy." --output returns.docx
```

Other clients can send `POST /api/documents` with a bearer access token and a JSON object containing `brief`. Successful responses use the Word MIME type and a download attachment. HTTP 401 indicates an invalid token, 403 a missing role, and 404 a disabled feature. Empty search results, incomplete model responses and unverifiable citations return 422. Dependency or persistence failures return 502. The ordinary chat routes keep their existing behavior. [Command-line client](examples/export_document.py)

## Grounding and replay

Each section contains a source ID and an exact quoted passage from the current Search results. The server checks these values, rejects model-supplied citation markers and links, and generates its own numbered references and source register. It renders all returned text as ordinary Word paragraphs. Source URLs, remote templates and remote images are never fetched. Verifying a quotation establishes its presence in the supplied excerpt. A reviewer must still assess whether the statement follows from it and whether the corpus is authoritative.

The server repeats authorization and retrieval for each request. The cache key includes the caller, brief, retrieved IDs/titles/excerpts in order, Search endpoint and index, model endpoint, deployment alias, model version and export format revision. An identical request returns the stored bytes without another model call. A source change or different caller gets a separate file. Concurrent requests can both reach the model. A conditional blob create chooses a single stored result, which both callers receive. The HTTP response carries `X-Document-Cache: created` or `hit` and disables HTTP caching. This feature bills Search queries, inference on cache misses, and blob operations and storage.

This variant uses the baseline's text Search index, Azure OpenAI JSON mode and private blob storage. Limit any scheduled indexer to the input container so generated documents stay outside the source corpus. Chat retains its Cosmos DB history. Export is keyed to its own brief and retrieved passages. Enterprise source synchronization, PDF extraction, Foundry IQ indexing skills and agentic retrieval, conversation-based template editing, and automated corpus governance require a separate ingestion and application design. The example produces one brief format.

## Offline evidence

### Check an existing Bicep deployment

The December 9 correction sets the Blob Data Contributor assignment explicitly on the `generated-documents` container in the emitted ARM template. Earlier templates could grant that role to the app identity across the resource group. Before upgrading an enabled deployment, list that identity's direct assignments at the resource-group scope and compare the assignment ID with the earlier export deployment record. Have the role owner coordinate removal of the confirmed overbroad assignment and apply the corrected template. An incremental ARM deployment can leave the old assignment in place. Verify that the app can write generated documents and has no unintended write access to sibling containers.

On December 9, 2026, Python 3.11.15 tests exercised the real Search, OpenAI and Blob SDKs against loopback HTTP services using a locally signed token. The suite checked the Word package, its cited text, rejection of invented IDs and quotes, callers with missing roles, replay isolation, concurrent uploads and storage failures. A sample downloaded through the route opened in Microsoft Word and rendered on one US Letter page. Four Terraform 1.13.5 mock plans and four Bicep 0.49.2 contract tests covered default-off and enabled resources. AzureRM 3.117.1 reported existing deprecation warnings. No Azure resources were deployed. [Application tests](examples/tests/test_word_export.py) · [Terraform tests](terraform/tests/model-selection.tftest.hcl) · [Bicep tests](bicep/tests/validate.py)

```sh
python -m pip install -r examples/requirements.txt
python -m unittest discover -s examples/tests -v
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

After publishing to your Azure environment, verify token issuance, private endpoint reachability where enabled, Search results from the intended corpus, the selected model's JSON-mode support, Blob permissions and the team's retention period.
