# Process and retrieve document images

Enable the managed Blob knowledge-source option when diagrams or charts carry information the document text omits. The release creates a knowledge source and knowledge base on the starter's Search service. Search generates a Blob data source, Content Understanding skillset, embedding skill, indexer and index. The skillset extracts and describes figures, projects the images into a private account and associates indexed passages with `image_path`. A retrieval request can include the figure in multimodal answer synthesis. The CLI also fetches a projected image from a document the answer cites. [Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ai-search-skillsets) · [Microsoft’s Python image-serving notebook, reviewed revision](https://github.com/Azure-Samples/azure-search-python-samples/blob/e571ae546aa2efe4eda21816c5010079382ba659/image-serving-example/image_serving.ipynb)

## Run the local checks

From `ai-ml/ai-search-vector-rag`, use Python 3.12 in a virtual environment, Terraform 1.13.5, Bicep CLI 0.49.2 and a local Azurite Blob process. The example uses Bash.

```bash
# In a second terminal
azurite-blob --blobHost 127.0.0.1 --location /tmp/image-demo-azurite --skipApiVersionCheck --disableTelemetry
```

```bash
python -m pip install -r image-serving/tests/requirements.txt
IMAGE_TEST_STORAGE='UseDevelopmentStorage=true' python -m unittest discover -s image-serving/tests -v
python -m pip check
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
bicep build-params bicep/images-example.bicepparam --stdout
```

The integration test uploads the synthetic PDF to Azurite, reads the actual embedded PNG with pypdf/Pillow, checks its two colored boxes and stores that projection. The production preview Search SDK exchanges real HTTP requests with a loopback fixture for source and knowledge-base creation, replay, ingestion status, indexed references and image-enabled or text-only retrieval. The CLI downloads the indexed asset with the Blob SDK and checks the ETag, size, MIME type and file signature. Azure runs the managed skillset, indexer, image verbalization and answer synthesis. Their extraction fidelity, grounding quality, latency and cost require a representative service run.

## Provision the image option

Use a dedicated Search corpus and resource group. Set `image_serving` in Terraform or `imageServing` in Bicep to the name and resource group of a **same-subscription Foundry account** with a supported multimodal chat deployment and a `text-embedding-3-large` deployment. The starter's baseline Azure OpenAI account has kind `OpenAI`. Standard extraction requires a Foundry account and its `services.ai.azure.com` endpoint. A suitable foundation is available in the Foundry starter. Verify offer, quota, supported model version, Search region and Content Understanding region with the target environment. The preview Search API is `2026-11-01-preview`. [Blob knowledge-source requirements](https://learn.microsoft.com/en-us/azure/search/agentic-knowledge-source-how-to-blob) · [Supported synthesis models](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-create-knowledge-base#supported-models) · [Foundry account starter](../../basic-foundry-chat/README.md)

Supply the **object ID** of the reader identity under `reader_principal_id` or `readerPrincipalId`. The Search managed identity reads the original corpus, writes to a separate asset account and receives Cognitive Services User and Cognitive Services OpenAI User on Foundry. The reader receives Search Index Data Reader and Storage Blob Data Reader on the asset account. The deployment identity must be able to assign those roles in both target resource groups. The release operator separately needs Search Service Contributor and Search Index Data Contributor. Uploading sample data needs Storage Blob Data Contributor on the source container. The image client uses Entra credentials. The baseline also supports API keys for its existing callers. [Asset and application permissions](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-image-serving#configure-asset-store-and-application-access)

Use your own unique names in a copy of the example. Choose one infrastructure format. Each outputs the same JSON settings for the data-plane CLI. These Bash examples assume an authorized deployment and a reviewed plan or what-if operation.

```bash
# Terraform
cp terraform/images.tfvars.example local-images.tfvars
# Edit local-images.tfvars, including the actual principal and Foundry resource.
terraform -chdir=terraform plan -var-file=../local-images.tfvars -out=image.plan
terraform -chdir=terraform apply image.plan
terraform -chdir=terraform output -json image_settings > image-settings.json
```

```bash
# Bicep, targeting an existing resource group
cp bicep/images-example.bicepparam bicep/local-images.bicepparam
# Edit bicep/local-images.bicepparam with the actual names and principal.
az deployment group what-if -g "$GROUP" -p bicep/local-images.bicepparam
az deployment group create -g "$GROUP" -n document-images -p bicep/local-images.bicepparam \
  --query properties.outputs.imageSettings.value -o json > image-settings.json
```

## Upload a sample and check retrieval

Use the original `documents` container. Generate the sample outside the repository. It contains an embedded figure with a blue box pointing toward an orange box. The page text supplies a title. Set the model and deployment variables to the actual names on the Foundry account. Both the skillset and the knowledge base use that multimodal chat deployment.

```bash
python image-serving/sample.py /tmp/service-handoff.pdf
SOURCE_ACCOUNT=$(python -c 'import json; print(json.load(open("image-settings.json"))["source_storage_id"].split("/")[-1])')
az storage blob upload --account-name "$SOURCE_ACCOUNT" --auth-mode login --container-name documents \
  --name service-handoff.pdf --file /tmp/service-handoff.pdf --overwrite false
python image-serving/images.py --settings image-settings.json prepare \
  --chat-model "$CHAT_MODEL" --chat-deployment "$CHAT_DEPLOYMENT" --embedding-deployment "$EMBEDDING_DEPLOYMENT"
python image-serving/images.py --settings image-settings.json wait
```

`prepare` returns the managed resource names. Pass the generated `index` to the reader. Retry `prepare` after a partial release. It recognizes an equivalent definition and reports a conflict if a reserved name already has different settings. `wait` checks the latest ingestion status, identifies failed items and times out after 30 minutes. Run `wait` again after resolving any indexing errors.

```bash
QUESTION='In the service handoff diagram, what color is the box receiving the arrow?'
python image-serving/images.py --settings image-settings.json ask "$QUESTION" --text-only
python image-serving/images.py --settings image-settings.json ask "$QUESTION" \
  --index "$GENERATED_INDEX" --save-image /tmp/cited-figure.png
```

Compare the answers and citations, then inspect the service's `image_activity`, including `imagesRetrieved`, `imagesSentToModel` and `verbalizationUsed`. An image-enabled request can succeed with zero images. The optional display lookup independently queries the generated index, restricts results to cited documents, validates references against the configured asset account/container and fetches one PNG or JPEG of at most 8 MiB. A match identifies a figure from a cited document. Search reports aggregate activity for the images supplied to the model. [Interpreting image-serving activity](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-image-serving#test-image-serving-end-to-end)

## Permissions, costs and cleanup

Keep one access group per corpus. Managed image serving does not inherit document-level permissions at the asset store. This sample scopes access at the service and asset-account level and uses authenticated public endpoints. Separate access groups, private links, per-document enforcement and a customer-facing viewer need their own design. Storage, Search, semantic processing, Content Understanding and both model deployments are billable. Start with the synthetic PDF and compare text-only and image-enabled results under the intended capacity.

For cleanup, remove the knowledge base `document-image-answers-v1` before its knowledge source `document-images-v1` through the Search management client. Removing the source removes its generated objects. Original PDFs and projected blobs need separate retention or deletion. Recheck the Foundry role assignments when removing the Search deployment, especially if the Foundry account is in another resource group. Bicep incremental deployment retains previously created resources when an optional argument is removed. [Image-serving lifecycle and cleanup](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-image-serving#clean-up-resources)
