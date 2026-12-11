# Reengineer a fixed-record mainframe job on Azure Batch

This example reimplements one scheduled ledger control-total job on an existing Linux Batch pool. It reads an immutable transfer from Blob Storage and publishes record counts, integer credit and debit totals, and net cents in a durable control blob. The original computation is included as a small [COBOL program](ledger.cob). The cloud worker keeps progress and totals in one conditional Blob write. [Microsoft mainframe batch architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/reengineer-mainframe-batch-apps-azure)

## Source and restart contract

The source is a fixed-block file with record length 18, encoded in IBM-037. Each record has an eight-character uppercase alphanumeric account, a one-character `C` or `D` direction, and nine unsigned DISPLAY digits representing cents. It contains no newline bytes or record descriptors. Preserve the transfer in binary mode. For the local GnuCOBOL comparison, the verifier transcodes each record from IBM-037 to an ASCII line before feeding the unchanged field values to the reference program. Client copybooks, packed decimals, variable-block formats, Db2/IMS, and JCL scheduling require their own conversion and reconciliation.

Use a unique batch ID for one immutable input version and keep its control blob. Each acknowledged chunk commits the input name and ETag, next record, counts and totals together. A concurrent worker must satisfy the previous control ETag before it can advance the cursor. A retried worker reads the winning control state. A replaced input or malformed record stops processing. A completed rerun returns the original receipt. Apply the input container’s immutability and retention requirements under the storage owner’s policy. [Azure Blob concurrency](https://learn.microsoft.com/azure/storage/blobs/concurrency-manage)

## Provision the worker access

Set `enable_mainframe_batch = true` for native or AVM Terraform, or `enableMainframeBatch = true` for native or AVM Bicep. Retain the starter’s regular Batch and networking settings. Choose a Linux pool with a supported, prepared node image. Install Python 3, Bash, `sha256sum` and the pinned packages from [requirements.txt](requirements.txt) in the Python environment used by non-admin tasks. Use the starter’s supported custom image or node bootstrap procedure. Grant the submitting identity Batch data-plane permissions and give the input publisher permission to upload the approved package and transfer file. Verify the pool subnet can reach the storage endpoint and Azure’s managed identity service.

Review the plan or what-if for a user-assigned identity attached to the Batch pool, two private containers, a reader role scoped to `ledger-input` and a contributor role scoped to `ledger-control`. The task selects this specific identity. Existing pool identities, including the Terraform starter’s general-purpose pool identity, keep their inherited permissions. Share the pool only with trusted workloads. For an isolated deployment, review the pool’s other identities, account permissions and network restrictions. [Batch pool identities](https://learn.microsoft.com/azure/batch/managed-identity-pools) · [Batch resource files](https://learn.microsoft.com/azure/batch/resource-files)

## Prepare and run one job

After deployment, save the value of Terraform’s `mainframe_batch` output (for example, `terraform output -json mainframe_batch`) or the Bicep `mainframeBatch.value` output object in `contract.json`. Inspect the pool, worker identity resource ID, client ID and both container URLs. Run the following from this directory with a new run directory and an approved test input.

```powershell
$batchId = 'close-20261201'
$inputName = 'source/close-20261201.fb'
$code = python ./make_job.py --contract ./contract.json --batch-id $batchId --input $inputName --output ./run-close-01
if ($LASTEXITCODE) { throw 'Could not prepare the job' }
az storage blob upload --account-name $storage --container-name ledger-input --name $code --file ./reconcile.py --auth-mode login --overwrite false
az storage blob upload --account-name $storage --container-name ledger-input --name $inputName --file ./close.fb --auth-mode login --overwrite false
az batch account login --resource-group $resourceGroup --name $batchAccount
az batch job create --json-file ./run-close-01/job.json
az batch task create --job-id "ledger-$batchId" --json-file ./run-close-01/task.json
az batch task show --job-id "ledger-$batchId" --task-id reconcile --query '{state:state,exitCode:executionInfo.exitCode,failure:executionInfo.failureInfo}'
```

The generated task downloads the content-addressed worker with its pool identity, verifies its SHA-256 before execution and passes an input URL and deterministic control URL. Inspect any preexisting package or input object before reusing it. For duplicate deliveries, look up the existing job and task before resubmitting. Batch permits two automatic task retries; the application checkpoint also survives later reactivation. An authorized operator or enterprise scheduler can submit the prepared job for each delivered file. [Azure Batch job CLI](https://learn.microsoft.com/cli/azure/batch/job) · [Azure Batch task CLI](https://learn.microsoft.com/cli/azure/batch/task)

Read `ledger-control/ledger-<batch-id>.json`. Only treat `complete=true` as final. Compare the source version, next record, credit/debit counts, cent totals and net cents with the reference spool record. A rejected transfer needs a corrected source object and a new batch ID. Where partial downstream effects exist in the original workload, add the domain transaction or idempotency controls before extending this sample.

## Reproduce the migration check

From this directory run `docker compose up --build --abort-on-container-exit --exit-code-from proof` and then `docker compose down`. The local project runs GnuCOBOL and the actual Azure Blob SDK against Azurite. It compares six fixed records, terminates a worker process after two records are committed, resumes two competing workers, retries a completed job, and rejects replaced and malformed transfers. The six-record fixture yields three credits, three debits and 1,000,000,064 net cents. Neither a mainframe host nor Azure credentials are needed for that test.

The local comparison exercises the supplied COBOL workload and the Blob worker. Production equivalence still requires the owner’s copybook, representative exports, JES/spool results, source scheduling dependencies and a hosted Batch run with the deployment’s identity.
