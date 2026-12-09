# Build, evaluate and promote a custom extraction model

The optional workload takes the Document Intelligence branch of the Architecture Center design. It trains a custom template model to extract `Ticket` and `Destination` from warehouse transfer forms. A version becomes eligible for ingestion only after it extracts both fields correctly from two held-out forms. The selected version runs every 15 minutes against new or updated files in the private `documents` container. [Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/build-deploy-custom-models)

## Training data and release

1. The release client generates five labeled synthetic training PNGs and two distinct held-out PNGs. Run `fixtures` to inspect all seven locally, including a per-file answer key. Training and evaluation use separate sets of ticket and destination values. [Fixture generator](custom-app/forms.py)
2. For each training PNG, the client calls the GA `prebuilt-layout` API. It finds a unique OCR word for each known field value, normalizes its four-point polygon to page coordinates and creates a matching `.labels.json`. It stores the five originals, OCR responses, labels and a shared `fields.json` together under a dedicated prefix. Ambiguous or missing words stop the build. [Microsoft labeling guidance](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/train/custom-labels)
3. The administration SDK submits a template build under an explicit ID such as `warehouse-v1`. It polls the operation and reads back the model and its training fingerprint. The fingerprint covers the image bytes, field schema, OCR results and labels. Rerunning the release reuses the same artifacts and model. A conflicting ID or unexpected file in the training prefix stops promotion.
4. The client analyzes both held-out documents using the built ID. Promotion requires four exact field matches and a confidence of at least 0.75 for each field. This threshold is a learning default. The release writes a create-only `model-releases/<model-id>.json` containing training and evaluation fingerprints. Document Intelligence makes a built model available directly by ID. The manifest controls which builds this starter consumes. [Custom template model training](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/train/custom-template)
5. The timer checks the selected release and model tag, then analyzes supported source files up to 12 MiB. The worker uses the Blob ETag during download and writes `results/custom/<model-id>/<source-version-hash>.json` with the source, ETag, content hash, trained version and extracted fields. An unchanged source version skips repeat inference after its result is saved. A changed ETag or selected model version produces a new result. One failed file leaves other successful outputs available. A crash or concurrent scan before a result is saved can repeat an inference request. [Release and extraction code](custom-app/workflow.py)

## Verify locally

Run the following from `ai-ml/ai-document-intelligence` in a Python 3.12 virtual environment. Start a disposable Azurite Blob instance in a second terminal. The tests only create and remove uniquely named local containers.

```bash
azurite-blob --blobHost 127.0.0.1 --location /tmp/custom-model-azurite --skipApiVersionCheck --disableTelemetry
```

```bash
python -m pip install -r custom-app/requirements.txt
python custom-app/release.py fixtures --output /tmp/warehouse-fixtures
MODEL_TEST_STORAGE='UseDevelopmentStorage=true' python -m unittest discover -s custom-app/tests -v
python -m pip check
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
bicep build-params bicep/custom-example.bicepparam --stdout
```

The tests run the production Azure SDKs against a loopback HTTP service and real Blob persistence in Azurite. They check label geometry on actual PNGs, build and analysis polling, service failure, rejection of incorrect held-out values, version collisions, promotion replay, changed inputs and Functions binding discovery. The OCR words and model predictions come from fixtures. A target resource is required to measure actual labeling quality, model accuracy, quotas, managed identity and timer operation.

## Stage resources

Use one infrastructure format and the same settings for the two stages. Start with `custom_model = {}` for Terraform or `param customModel = {}` for Bicep. The stage adds the two private model containers and enables a system-assigned identity on the Document Intelligence account. The service uses that identity to read the training container. Document Intelligence and the storage account must be in the same supported region. The baseline user-assigned identity remains available to existing callers. [Terraform parameters](terraform/custom-model.tfvars.example) · [Bicep parameters](bicep/custom-example.bicepparam) · [Managed identity requirements](https://learn.microsoft.com/en-us/azure/ai-services/document-intelligence/authentication/managed-identities)

Use an operator identity allowed to build, read and analyze document models, and to create/read the labeled training artifacts and the release records. Deployment requires authority to create the resource groups or resources and role assignments. For real data, control who can write or delete these model versions, training artifacts and release manifests. The built-in Cognitive Services User role grants broader service access than a narrowly scoped custom inference role. Review it for production.

After provisioning the stage, export settings for the Python client. The Bicep command uses the actual deployment and resource group names.

```bash
# Terraform
terraform -chdir=terraform output -json model_settings > model-settings.json

# Bicep
az deployment group show -g "$GROUP" -n "$DEPLOYMENT" --query properties.outputs.modelSettings.value -o json > model-settings.json
```

Submit and evaluate the synthetic template. If a build is still running after a timeout or another operator has submitted the same ID, inspect its operation status and rerun the release after it completes. A failed evaluation leaves the previous promoted version selectable.

```bash
python custom-app/release.py publish --model-id warehouse-v1 --settings model-settings.json
```

## Run the selected version

Once `publish` succeeds, set `custom_model = { model_id = "warehouse-v1" }` in Terraform or `param customModel = { modelId: 'warehouse-v1' }` in Bicep. Preview and deploy. The release stage creates a Linux Basic App Service plan and a Python 3.12 Functions v4 app. This dedicated plan keeps the timer running. The host uses a separate storage account. Its system-assigned identity reads source documents and release manifests, calls Document Intelligence and writes result blobs. Build the code on the target platform using Azure Functions Core Tools v4. The Function name starts with `fn-docintel-`.

```bash
# From the starter root, set FUNCTION_APP to the Azure Function App name.
(cd custom-app && func azure functionapp publish "$FUNCTION_APP" --python --build remote)
python custom-app/release.py sample --output /tmp/transfer-demo.png
az storage blob upload --account-name "$DATA_ACCOUNT" --auth-mode login --container-name documents \
  --file /tmp/transfer-demo.png --name transfer-demo.png --overwrite false
```

Let the timer process the input or invoke the same scan using a suitable operator identity. Inspect the generated JSON to compare its version, source and field values with the input.

```bash
python custom-app/release.py scan --model-id warehouse-v1 --settings model-settings.json
az storage blob list --account-name "$DATA_ACCOUNT" --auth-mode login --container-name results \
  --prefix custom/warehouse-v1/ --query '[].name' -o tsv
```

The worker supports PNG, JPEG, PDF and TIFF. Account-tier file limits also apply. A new model release or an updated input intentionally creates separately addressable results. To roll back, point the worker at a previously evaluated model whose release manifest still exists. Keep the old model, its release record and any required outputs until consumers have transitioned.

The article also describes custom Language models, Azure ML training and fine-tuning Azure OpenAI. This implementation covers the Document Intelligence extraction branch and timer-based ingestion. Production evaluation needs varied layouts, more held-out samples, an appropriate confidence threshold and measured cost and throughput. Training, document analysis, the dedicated app plan, logging and storage can incur charges. Stop the app or retire the dedicated resources when the experiment ends. Clean up only selected model versions after checking downstream use. Bicep incremental deployments retain resources previously enabled by optional settings.
