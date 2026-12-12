# Skytap Power migration pilot

The Azure Migrate project can host a private handoff for an approved AIX root volume image or IBM i save file. A source operator stages the backup in Azure Blob Storage. A separate restore identity retrieves the byte-for-byte copy. Skytap (now Kyndryl Cloud Uplift) supplies the regional Power environment and operating system entitlement.

## Azure staging and target identity

Deploy one of [Terraform](terraform/landing.tf) or [Bicep](bicep/landing.bicep) against the existing Azure Migrate storage account. Supply separate Entra object IDs for backup and restore. Their Blob Data Contributor and Blob Data Reader assignments are scoped to `skytap-power-pilot`. Use a dedicated account with restricted network access and encryption appropriate to the classification of the backup. Establish private connectivity and DNS from the migration hosts. The deployment creates the private container and the scoped assignments. An operator needs rights to create those resources and assignments.

Install `azure-identity`, `azure-storage-blob` and `requests` in the operator's Python environment. On the approved source host or transfer workstation, stage the file under a fresh pilot identifier. Save its SHA-256 separately with the source inventory. From the restore workstation, supply that original digest, a fresh destination file on a filesystem with hard-link support and the reader identity. The staging client verifies uploaded bytes and conditionally creates the manifest. Retrying the same pilot verifies the original image. A competing image cannot change the original manifest. Retain or remove pilot assets according to the backup retention agreement.

```text
python transfer.py stage aix wave-1 LPAR1 https://<account>.blob.core.windows.net ./lpar1.mksysb
python transfer.py retrieve aix wave-1 LPAR1 https://<account>.blob.core.windows.net ./restored.mksysb --expected-sha256 <source-digest>
```

With the Skytap API token in `SKYTAP_API_TOKEN` and its username in `SKYTAP_USER`, run the following before restoring. Use the exact guest OS value from the approved Power template, the allocated VM ID and the regional name displayed in Skytap. Retain the output with the change record. The two authenticated GETs check the region, environment and VM identities, Power architecture, guest OS and individually reported virtual disk sizes. Compare disk layout and external dependencies separately with the source inventory. The check does not change the VM. [Skytap API authentication](https://help.skytap.com/api-quick-start.html) · [Skytap environment and VM API](https://help.skytap.com/API_v2_Documentation.html)

```text
python target.py <environment-id> <vm-id> <exact-vm-name> <region> <guest-os> <required-disk-MiB>
```

## Restore the AIX application

Use a disposable AIX LPAR whose smoke application and representative data are contained in `rootvg`. Place `aix/pilot-smoke.sh` and `aix/sample.csv` there for the supplied sample or select an approved local application with a deterministic read-only CLI taking one file argument. Mark the application executable. Inventory the application's other dependencies with its owner. The helper records AIX level, LPAR characteristics, VGs, PVs, LVs, and mounts. It refuses to represent files stored outside `rootvg` as part of the mksysb. User volume groups, remote storage, database quiescence, licenses and integration endpoints require separate treatment.

1. With a quiesced workload, OpenSSL and an external backup NFS mount, run `sh guest.sh capture /evidence/new-source /opt/pilot/pilot-smoke.sh /opt/pilot/sample.csv /mnt/backup/new.mksysb` from `aix/` on the source partition. Capture requires native permission to run mksysb. Protect the source evidence independently. Stage and retrieve the image with the commands above.
2. Provision an isolated target and a NIM master with matching SPOTs from the licensed regional Power templates. On the NIM master, register the retrieved image and target client, select the matching mksysb/SPOT for the disposable target in SMIT, and boot the target from NIM. Check the client with `lsnim -l`, complete the vendor's console/boot sequence and keep the assigned Skytap network settings. Use the operator-authenticated restore workflow. [Create an AIX VM from mksysb](https://help.skytap.com/kb-aix-creating-skytap-vm-from-mksysb.html)
3. On the restored AIX guest run `sh guest.sh verify /evidence/new-target /opt/pilot/pilot-smoke.sh /opt/pilot/sample.csv`. Bring both evidence directories to the review host and run `python aix/verify.py ./source ./target`. It checks the OS level, program, data and actual smoke output and requires both disk inventories. Compare actual PV/VG and network mapping with the approved target plan. The example returns two items and 1,225 minor currency units. Keep the restore job and native application results with the signed-off pilot. [Azure AIX architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/migrate-aix-workloads-to-azure-with-skytap)

## Verification

Run the two Terraform mock plans and the Bicep snapshot from this directory with `terraform -chdir=terraform test` after initialization and `python tests/check_landing.py` with Bicep on PATH. Use `python tests/check_aix.py` with a POSIX shell, awk and OpenSSL available. Set `POSIX_SHELL` if needed. The local test executes the sample application and inventory script with fixture AIX commands and follows the same reconciliation used by the restore operator. Run `python tests/blob_drill.py <npm-azurite-dir>/dist/src/blob/main.js` using Node.js and Azurite 3.35.0 for a real offline transfer byte, replay and corruption test. The local tests use synthetic images and vendor API payloads. Native source inventory, licensed NIM/Skytap restore and application results from the restored guest are live acceptance items.
