# Measure Software Carbon Intensity on Azure Functions

This example turns a workload's energy readings, allocated embodied emissions and completed work into grams of CO₂ equivalent per functional unit. A .NET 11 HTTP function stores the submitted measurement and its calculated score in separate ADLS Gen2 containers. It implements the data lake and scoring steps of Microsoft's architecture. Supply source measurements from your own meter or export. Source connectors, Power BI reports and carbon-aware routing sit downstream or upstream of this example. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/measure-azure-app-sustainability-sci-score) · [SCI specification](https://sci.greensoftware.foundation/)

## Measurement contract

Choose a consistent workload boundary, reporting window and functional unit, such as one invoice processed. Each item in `energy` covers a separate portion of the window's consumption. Supply its kWh and corresponding grid intensity in grams CO₂e per kWh. Avoid overlapping readings. Allocate embodied emissions to the same workload and window. Enter an explicit zero only when the allocation justifies it. The result depends on the quality and scope of those inputs.

The score is `(sum(kWh × grams CO₂e/kWh) + embodied grams CO₂e) / completed units`. In the [synthetic invoice measurement](measurement.json), operational emissions total 9,000 g, allocated embodied emissions are 200 g, and the workload completes 400 invoices. The result is **23 g CO₂e per invoice**.

Send the JSON with `PUT /api/measurements/{guid}`. Use one GUID for each measurement and reuse it for retries. The first successful request returns HTTP 201. Replaying the same bytes returns HTTP 200 with the stored result. Reusing the ID for different bytes returns 409. Invalid measurements return 400 and payloads larger than 64 KiB return 413. Both containers use the key `{guid}.json`. If only the raw write succeeds, resending the same request completes the score write. A correction uses a new GUID.

## Test locally

From this directory with .NET SDK 11, Azure Functions Core Tools 4 and Azurite installed:

```powershell
dotnet test tests/CarbonIntensity.Tests.csproj
azurite --skipApiVersionCheck
```

Leave Azurite running. In a second shell open the `app` directory and start the worker:

```powershell
$env:AzureWebJobsStorage = "UseDevelopmentStorage=true"
$env:FUNCTIONS_WORKER_RUNTIME = "dotnet-isolated"
$env:AZURE_FUNCTIONS_ENVIRONMENT = "Development"
$env:DOTNET_ENVIRONMENT = "Development"
$env:SCI_USE_AZURITE = "true"
func start
```

From this directory in a third shell, install the test dependency and run the HTTP and persistence checks:

```powershell
python -m pip install azure-storage-blob
python tests/smoke.py
```

The [smoke test](tests/smoke.py) seeds containers in Azurite, calls the running worker and reads back both blobs. It covers a new measurement, a retry, recovery after the first write, conflicting content and invalid input.

## Provision and publish

Use the [Terraform Flex host](../../terraform/main.tf) with `sci_storage_account_name` set to a globally unique name. Preview with `terraform -chdir=terraform init`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform plan` from the starter root. For Bicep, edit the [sample parameters](../../bicep/sci-example.bicepparam) and preview from the `bicep` directory using `az deployment group what-if --resource-group <group> --parameters sci-example.bicepparam`. Both formats add a dedicated hierarchical-namespace account, two private containers and a Blob Data Contributor grant on each container for the worker's system-assigned identity. Billing covers the host, storage, requests and optional monitoring.

After infrastructure provisioning and role propagation, use `func azure functionapp publish <function-app-name>` from the `app` directory to deploy the worker to the .NET 11 Flex host. Submit a measurement from a trusted client with a function key in the `x-functions-key` header. The worker authenticates to storage with its identity. Grant a reporting principal Storage Blob Data Reader on `scores` for downstream analysis. The caller is responsible for retaining measurement provenance and selecting an appropriate retention period.

For a dedicated trial, review the state before removing its resources. Keep or export raw measurements and scores before deleting the lake. Switching off the storage option in Terraform plans removal of the managed measurement data. Incremental Bicep deployments retain previously provisioned resources when an option is turned off.
