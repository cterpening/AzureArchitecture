# Forecast the quantity of the next order

This example implements the batch training and scoring stages of Microsoft's next-order and many-model designs. Each store/SKU pair gets a model. A versioned family model routes requests, including new pairs. The sample uses synthetic quantities and the CPU cluster provided by the starter. [Next-order forecasting](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/next-order-forecasting) · [Many-model training and scoring](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/many-models-machine-learning-azure-machine-learning)

## Run locally

From this directory, use Python 3.12. Training and scoring use the standard library. Use a fresh output directory for each distinct training input or scoring request set.

```powershell
python forecast.py train --orders orders.csv --cutoff 2026-01-05 --workers 2 --models run/models --evaluation run/evaluation
python forecast.py score --models run/models/family --requests requests.csv --out run/predictions
Get-Content run/evaluation/metrics.json
Get-Content run/predictions/predictions.jsonl
python -m unittest discover -p test_forecast.py -v
```

Supply one daily quantity for each observed store/SKU pair. A missing date means no observation. Aggregate same-day orders to the agreed business grain before running this example. Training includes dates through the cutoff and chooses among last-order, smoothed level, and linear trend by rolling one-step validation. Each worker fits an entity independently on its most recent observations. The evaluator compares the next observed order after the cutoff to both the forecast and the last known quantity. A new store/SKU uses the SKU’s training median. A new SKU uses the training population’s median. The output records which route supplied the prediction.

On the fixture the next quantities are 12 and 25 for the two known pairs. Their mean absolute error is 0 units versus 1 for the last-order baseline. The input is deliberately small. Before using the results for replenishment, compare error, cold-start frequency and business cost over multiple cutoff dates on approved data.

Training writes an individual artifact per entity, a routed family, and evaluation metrics. Versions are SHA-256 digests of the model contents. A replay accepts identical bytes and refuses to replace a different artifact. Use a local filesystem supporting hard links. Azure jobs use local staging with download/upload modes. The worker loads the selected batch into memory and uses processes on one compute node. For a larger workload partition the data, measure memory per worker and design distributed aggregation of fallback statistics.

## Run on Azure Machine Learning

1. Preview the [Terraform](../../terraform/order-forecast.tf) starter with your usual variables and `enable_order_forecast=true`, or the [Bicep](../../bicep/main.bicep) group deployment with `enableOrderForecast=true`. The default for both is off. Enabling it adds private `ordersource` and `orderresults` containers, matching Azure ML datastores, and container-scoped role assignments for the existing compute identity. The source role is Storage Blob Data Reader. The results role is Storage Blob Data Contributor. Check your workspace and compute creation permissions, managed identity access to dependencies, region and CPU quota.
2. With an authorized operator, upload the example CSVs as `demo/orders.csv` and `demo/requests.csv` to the `ordersource` container. Use `az storage blob upload --auth-mode login` with the actual account, container, blob name and file. The submitting identity needs permission to submit jobs, read training outputs and register models. Allow time for role propagation. Keep local customer files and run outputs outside the job’s code upload.
3. Run the commands below from the example directory with the Azure CLI ML extension. Set the group, workspace and compute to the outputs of your deployment. The job specs use the public Microsoft curated scikit-learn image pinned by digest. The training process itself uses Python's standard library. The jobs stage inputs by identity and write to a job-specific prefix. Review metrics before registering a run. [Command jobs](https://learn.microsoft.com/en-us/azure/machine-learning/reference-yaml-job-command?view=azureml-api-2) · [Identity-based data access](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-identity-based-data-access?view=azureml-api-2)

```powershell
$train = az ml job create -g $group -w $workspace -f train.yml --set compute="azureml:$compute" -o tsv --query name
az ml job stream -g $group -w $workspace -n $train
az ml job download -g $group -w $workspace -n $train --output-name evaluation --download-path $reviewDirectory

python -m pip install -r requirements.txt
$version = python register.py --subscription $subscription --resource-group $group --workspace $workspace --job $train
az ml job create -g $group -w $workspace -f score.yml --set compute="azureml:$compute" inputs.models.path="azureml:order-family:$version"
```

Use a separate virtual environment outside the code directory. The registration command downloads the named training output, validates the model files, then registers the individual and family folders from that output. Repeating it reuses versions tagged with the same content digest. The scoring job uses the chosen registered family version. Review its `predictions` output and compare with the local fixture before substituting real inputs. [Register models from a job output](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-manage-models?view=azureml-api-2)

The base starter can incur storage, registry, monitoring and compute charges. CPU nodes can scale to zero between jobs. Monitor job cost and retention of model artifacts, which can contain business identifiers. For a dedicated lab, retain the required data, retire model versions referencing the output, then remove resources using the original Terraform state or dedicated Bicep resource group. Removing a conditional Bicep declaration in incremental mode leaves existing resources in place.

## Verification and scope

With the Python dependencies installed, run `python -m unittest discover -v` here. From the starter root run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, `terraform -chdir=terraform test` and `python bicep/tests/validate.py --bicep bicep`. Tests cover the default and enabled storage grants, held-out quantities, routing, stale or conflicting artifacts, model registration, and both Azure ML job definitions. Cloud data-plane permissions, job completion and real model quality require a target workspace. Online endpoints, Fabric, Data Factory source ingestion and downstream Power BI/Power Apps consumers are outside this batch workflow.
