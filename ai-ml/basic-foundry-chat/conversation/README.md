# Post-call analytics and conversation search

This optional worker processes recordings after a call ends. It implements two workflows from the Architecture Center.

| Workflow | What you can run |
| --- | --- |
| Post-call analytics | A daily Container Apps Job reads WAV files from private Blob Storage and submits them to the Foundry Content Understanding `prebuilt-callCenter` analyzer. It saves speaker-separated transcripts, summaries, sentiment, topics and any extracted people, companies or categories as JSON. This implements the article's Content Understanding branch. [Call center analytics](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/call-center-openai-analytics) |
| Conversation knowledge mining | The job embeds each utterance, stores its recording, speaker, time range and topics alongside the vector in Azure AI Search, and exposes hybrid text/vector search through a CLI. Analysts can locate the exact passage in the original recording. [Conversation knowledge mining](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/unlock-insights-from-conversational-data) |

The searchable unit is one speaker turn. The worker uses request-level model aliases and a dedicated `call-embeddings` deployment of `text-embedding-3-large`. It requests 256 dimensions for the `call-passages-v1` index. Both infrastructure formats retain the starter's regional Standard defaults. Content Understanding uses its geography processing option, which can encompass more than one Azure region. Verify the analyzer's `supportedModels`, availability, geography, quota and cost for your intended environment. [Model deployment options](https://learn.microsoft.com/en-us/azure/ai-services/content-understanding/concepts/models-deployments) · [Audio fields and diarization](https://learn.microsoft.com/en-us/azure/ai-services/content-understanding/audio/overview)

The local fixture uses the foundation's `chat-model` deployment. The December 9 review found that the starter configures GPT-5.1 `2025-11-13` and the Content Understanding service table lists GPT-5.1 `2025-12-11`. Before a cloud run, check the analyzer and regional offer. Use `conversation.completion_deployment` (Terraform) or `conversation.completionDeployment` (Bicep) to point to a compatible same-account deployment. The worker reads this setting as `CALL_COMPLETION_DEPLOYMENT`; set the same variable when running a batch locally against Azure. [Supported model versions](https://learn.microsoft.com/en-us/azure/ai-services/content-understanding/service-limits#supported-generative-models)

## Test locally

From `ai-ml/basic-foundry-chat`, create a separate Python 3.12 environment. Start the Azurite Blob emulator in a second terminal with its default local account and a disposable data directory. The storage integration test creates two uniquely named containers and removes them after the test.

```bash
azurite-blob --blobHost 127.0.0.1 --location /tmp/call-worker-azurite --skipApiVersionCheck --disableTelemetry
```

```bash
python -m pip install -r conversation/requirements.txt
CONVERSATION_TEST_STORAGE='UseDevelopmentStorage=true' python -m unittest discover -s conversation/tests -v
python -m pip check
docker build -t conversation-worker:local conversation
docker run --rm conversation-worker:local python calls.py --help
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
bicep build-params bicep/conversation-example.bicepparam --stdout
```

The tests send a synthetic WAV and scripted service responses through the production Azure Content Understanding, OpenAI and Azure AI Search clients over loopback. They exercise partial indexing and restart against Azurite, assert extracted business fields and check that hybrid queries return time-cited turns. They validate request/response contracts and persistence. Speech recognition, sentiment accuracy and search relevance need representative audio and service-side evaluation.

## Stage resources and release

1. From the starter root, use the existing Terraform or Bicep instructions. Set `conversation = {}` for Terraform or `param conversation = {}` for Bicep. The examples show the embedding capacity. This creates the private containers, worker identity, permissions and regional model before scheduling the job. [Foundation instructions](../README.md) · [Terraform example](../terraform/conversation.tfvars.example) · [Bicep example](../bicep/conversation-example.bicepparam)
2. Sign in through Azure CLI as the release operator. Index preparation needs Search Service Contributor. Building the image needs permission to build and publish in the registry. The worker gets a separate managed identity with read access on the recordings, write access on the insights, Foundry analysis and embedding access, Search index data write and registry pull. In the example commands, set the same prefix and group you used for the foundation. When running from your workstation, use your signed-in Azure CLI credential and leave `AZURE_CLIENT_ID` unset.

```bash
export PREFIX='youruniqueprefix'
export GROUP="rg-${PREFIX}-chat"  # Use the actual target group for Bicep.
export SEARCH_ENDPOINT="https://${PREFIX}-knowledge.search.windows.net"
export CONTENT_ENDPOINT="https://${PREFIX}ai.services.ai.azure.com"
export OPENAI_ENDPOINT="https://${PREFIX}ai.openai.azure.com/openai/v1/"
export STORAGE_ENDPOINT="https://${PREFIX}calls.blob.core.windows.net"
python conversation/calls.py prepare
az acr build --registry "${PREFIX}acr" --platform linux/amd64 --image conversation-worker:v1 conversation
az acr repository show --name "${PREFIX}acr" --image conversation-worker:v1 --query digest -o tsv
```

3. Set `conversation.image_digest` (Terraform) or `conversation.imageDigest` (Bicep) to that full `sha256:` digest. Preview the changes and deploy the same entry point again. The job runs at 02:00 UTC with one replica, a one-hour timeout and one retry. Each invocation scans recordings and skips completed ones.
4. Use a synthetic or approved WAV up to 16 MiB and keep it outside the image build context. The uploader needs Storage Blob Data Contributor on the recordings container. Use the SHA-256 of the file as its name. The following Bash commands upload one clip, start a run and read its saved report after the execution succeeds. Reading the report needs Storage Blob Data Reader on insights.

```bash
export WAV=/path/to/approved-sample.wav
DIGEST=$(python -c 'from hashlib import file_digest; import sys; print(file_digest(open(sys.argv[1],"rb"), "sha256").hexdigest())' "$WAV")
az storage blob upload --auth-mode login --account-name "${PREFIX}calls" --container-name recordings --file "$WAV" --name "${DIGEST}.wav" --overwrite false
az containerapp job start --resource-group "$GROUP" --name "${PREFIX}-calls"
az containerapp job execution list --resource-group "$GROUP" --name "${PREFIX}-calls" -o table
az storage blob download --auth-mode login --account-name "${PREFIX}calls" --container-name insights --name "v1/${DIGEST}.json" --file report.json
```

5. Run a hybrid query using Search Index Data Reader and Cognitive Services OpenAI User. Results contain `recording`, `startMs`, `endMs`, `speaker`, `text` and `topics`. Listen to the corresponding interval to check the transcript and model interpretation.

```bash
python conversation/calls.py query "When will the order arrive?"
```

## Recovery, data handling and limits

The source read uses the Blob ETag and verifies the recording hash. The worker saves the report with create-only semantics before writing search passages. After a partial Search write, another run reads the saved report and upserts the same passage IDs. A completed marker skips further analysis and embedding. A crash or concurrent run before saving the report can repeat paid analysis. A failure during indexing can repeat embeddings. A recreated index can be repopulated with `python conversation/calls.py batch --reindex` under the worker's data permissions. The worker logs a hash of failed input names and the exception type. It continues processing other files and exits unsuccessfully if any failed.

Recordings, extracts and indexed utterances can contain personal data. This sample retains the original transcript and provides shared corpus-level Search access. Use samples suitable for everyone with access. For customer recordings, establish retention, consent, redaction and access boundaries for the audio, derived JSON and Search documents. Removal must address all three stores and the completion marker. Protect the service endpoints according to the intended deployment. The Container Apps job, storage, ACR, Search, model tokens and audio processing can incur charges.

The learning scope covers audio upload, scheduled analysis, structured reports and cited retrieval. The articles also describe source-system synchronization, pre-existing text transcripts, a separate Speech/Language flow, SQL analytics, custom topic modeling, Power BI or CRM reporting, Foundry IQ, conversational orchestration and Cosmos DB chat history. These are extensions. The base chat UI uses a separate index. Verify the deployed job's managed identity, model availability, private data controls and retrieval quality in the target subscription before connecting real calls. [Starter architecture](../ARCHITECTURE.md)
