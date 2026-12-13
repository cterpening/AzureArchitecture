# Azure Quantum integration with a classical application

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

A Python client prepares a two-qubit Bell circuit, submits it to the IonQ simulator through Azure Quantum, polls the job and calculates the probability of the expected measurement parity. The caller chooses even or odd parity and the shot count. The two infrastructure entry points provision the workspace, its dedicated job storage and permissions. The same circuit also runs entirely on a developer machine.

This starter implements the **direct integration** model. The article's alternative workflow-orchestrated model, including HPC or GPU pipeline stages and a workflow scheduler, remains outside its scope. The client runs locally. The starter provisions neither a hosted application nor a physical quantum computer. [Microsoft Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/quantum/quantum-computing-integration-with-classical-apps)

## Run the application locally

Use Python 3.12. From this directory, create and activate a virtual environment, then run the following commands. On Windows, activate with `.venv\Scripts\Activate.ps1`. On macOS or Linux, run `source .venv/bin/activate`.

```console
python -m venv .venv
```

```console
python -m pip install -r app/requirements.txt
python app/quantum_app.py simulate --parity even --shots 100
python app/quantum_app.py simulate --parity odd --shots 100
python -m unittest discover -s app -v
```

An ideal even circuit produces only `00` and `11`. The odd circuit produces only `01` and `10`. Each returns `parity_probability` of 1. Individual counts vary between runs. The local simulator runs the OpenQASM directly. The Azure path explicitly compiles the same source for the QIR Base profile required by the IonQ simulator. The tests check the profile in the uploaded bytes for both circuits. They intercept the Azure SDK's HTTP transport and exercise provider discovery, blob upload, job creation, polling and the SDK's v2 result decoder with fixture responses. They use no Azure credentials or quota. [IonQ target execution profile](https://learn.microsoft.com/en-us/azure/quantum/provider-ionq#quantum-simulator) · [Microsoft QDK job submission](https://learn.microsoft.com/en-us/azure/quantum/how-to-submit-jobs-python)

## Azure prerequisites and deployment

Choose a subscription and region that offer IonQ in an Azure Quantum V1 workspace. Register `Microsoft.Quantum` and the Azure resource providers for Storage, Log Analytics and Monitor as needed. The deploying identity needs permission to create the resources and role assignments at their target scopes. Select a globally unique name for a **new dedicated storage account**, the object ID of the Entra group that will submit jobs, and an approved IonQ SKU. Review the subscription's terms, regional offering, quota and pricing before deployment. List the offerings with the Azure CLI quantum extension. The sample value `pay-as-you-go-cred` illustrates the input. [Quantum CLI workspace commands](https://learn.microsoft.com/en-us/cli/azure/quantum/workspace) · [IonQ provider object example](https://learn.microsoft.com/en-us/powershell/module/az.quantum/new-azquantumproviderobject)

```console
az quantum offerings list --location eastus --output table
```

| Behavior | Terraform | Bicep |
| --- | --- | --- |
| Resource group and location | Creates a dedicated group, defaults to `eastus` | Deploys into an existing dedicated group, defaults to its location |
| Job storage | New Standard LRS StorageV2 account, HTTPS, TLS 1.2, no anonymous blobs or shared keys | Same |
| Workspace | V1, one IonQ offering, system identity, workspace API keys disabled | Same |
| Workspace storage grants | Storage Account Contributor and Storage Blob Data Contributor on the dedicated account | Same |
| Job submitter | Optional Entra group gets Quantum Workspace Data Contributor on the workspace | Same |
| Monitoring | Enabled by default, blob read/write/delete audit logs sent to a dedicated 30-day Log Analytics workspace | Same. Set `enableMonitoring` to false to omit both resources |

Azure Quantum requires a reachable public endpoint on custom storage. Workspace data access extends to job data associated with the linked account. Keep unrelated data in separate accounts and use distinct workspaces for groups with separate confidentiality requirements. The workspace identity receives the two roles used by Microsoft's deployment template. Group members use Microsoft Entra authentication and workspace-scoped job permissions. Microsoft specifies January 11, 2027 for the new data-role requirements. [Workspace setup and data roles](https://learn.microsoft.com/en-us/azure/quantum/how-to-create-workspace) · [Storage access boundaries](https://learn.microsoft.com/en-us/azure/quantum/security-workspace-storage-boundaries) · [Microsoft deployment template](https://github.com/Azure/azure-cli-extensions/blob/main/src/quantum/azext_quantum/operations/templates/create-workspace-and-assign-role.json) · [Quantum ARM schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.quantum/workspaces)

**Terraform.** Copy the [example inputs](terraform/terraform.tfvars.example) to `terraform/terraform.tfvars` and replace the sample values, including `submitter_group_id`. Provide `ARM_SUBSCRIPTION_ID` and use a signed-in Azure CLI session or an authorized Terraform identity. Preview the [configuration](terraform/main.tf), review the saved plan and apply it to the dedicated sandbox.

```console
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=quantum.tfplan
terraform -chdir=terraform apply quantum.tfplan
terraform -chdir=terraform output -raw workspace_id
terraform -chdir=terraform output -raw workspace_location
```

**Bicep.** Copy [example.bicepparam](bicep/example.bicepparam) to `bicep/sandbox.bicepparam`. Replace the sample values, including the submitter group. Use a dedicated resource group you may delete. The last command prints the workspace ID and location. [Bicep entry point](bicep/main.bicep)

```console
az group create -n rg-quantum-demo -l eastus
az deployment group what-if -g rg-quantum-demo --parameters bicep/sandbox.bicepparam
az deployment group create -g rg-quantum-demo --name quantum-demo --parameters bicep/sandbox.bicepparam --query properties.outputs
```

## Submit, monitor and retrieve a cloud result

Sign in as a member of the authorized group and allow role assignments time to propagate. A blank submitter group skips that assignment. Supply the workspace resource ID and location from deployment. The client uses `DefaultAzureCredential`. Use a new request UUID for each intended run and keep it with the original arguments. The example commands use shell placeholders.

```console
python -c "import uuid; print(uuid.uuid4())"
python app/quantum_app.py submit --workspace-id <workspace-id> --location <region> --request-id <request-uuid> --parity odd --shots 100
python app/quantum_app.py status --workspace-id <workspace-id> --location <region> --job-id <returned-job-id>
python app/quantum_app.py wait --workspace-id <workspace-id> --location <region> --job-id <returned-job-id> --timeout 120
python app/quantum_app.py result --workspace-id <workspace-id> --location <region> --job-id <returned-job-id>
```

The client prints the job ID before its first service call. Reuse the original request UUID **and all original inputs** after an interruption. The circuit, shot count, workspace and request UUID determine one job ID. A retry returns the matching existing job or submits under that same ID. Each attempt stages a fresh input blob to recover if an earlier upload completed before job creation. Extra input blobs use space until cleanup. Changing an input or the request UUID represents a new run. A polling timeout leaves the job available by ID. Failed and cancelled jobs return an error. The client accepts 1 to 1,000 shots and fixes the Azure target to `ionq.simulator`.

**Cost and cleanup.** Microsoft lists the IonQ idealized simulator as free. Azure Storage capacity, operations and Log Analytics ingestion or retention can incur charges. Other offers and hardware have separate terms. Review the subscription's current prices before applying the templates. Remove the Terraform deployment with `terraform -chdir=terraform plan -destroy` and `terraform -chdir=terraform destroy`. For the Bicep sandbox, delete the dedicated resource group with `az group delete -n rg-quantum-demo` after preserving any needed results. Removing the storage account removes job payloads and results. [IonQ target and pricing](https://learn.microsoft.com/en-us/azure/quantum/provider-ionq)

## Verification

The December 9, 2026 local checks used Terraform 1.13.5 with AzureRM 4.58.0 and AzAPI 1.15.0, Bicep 0.49.2, Python 3.12, QDK 1.34.0 and Azure Quantum SDK 3.14.0. The Bicep checks evaluate both monitoring configurations, scoped grants and a negative control for shared keys. The Terraform suite runs mock plans for the default layout, a submitter group with monitoring disabled and a rejected empty offering. The application suite runs both local circuits, inspects uploaded QIR, recovers interrupted job submissions, verifies result decoding and checks permission errors and terminal failures.

```console
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py
python -m unittest discover -s app -v
```

Use `--bicep <executable>` to point the snapshot checker at a specific CLI. The repository evidence is local. Regional offer availability, marketplace acceptance, tenant permissions, cloud job completion and billing still need an approved Azure subscription run.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Quantum/workspaces.

**Terraform.** The original deploys Microsoft.Quantum/workspaces. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.39 | $11.76 | $141.10 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
