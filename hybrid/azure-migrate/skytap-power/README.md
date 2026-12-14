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

## Restore an IBM i library and run a target job

Use two disposable IBM i partitions with distinct relational database names, compatible OS levels and current Db2 for i group PTFs. Prepare the Skytap IBM i partition from the licensed regional Power template, verify its identity with `target.py`, and record releases, PTF group levels, storage/ASP maps, job queue, language/CCSID and owner/grantee profiles. The pilot restores a self-contained library. Coordinate system objects, authorities backed by external authorization lists, journaling, other application libraries and IFS data separately when testing a larger save set. A full-system recovery requires the vendor's NIS or BRMS restore sequence and appropriate licensed media. [Skytap IBM i migration](https://help.skytap.com/importing-power-ibmi-using-nis.html) · [Azure IBM i architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/migrate-ibm-i-series-to-azure-with-skytap)

1. On the source, create a pilot application library such as `PILOTSRC` and separate staging library such as `PILOTXFER`. Run [sample.sql](ibmi/sample.sql) to create two sample records and the batch result table. Add a pilot reader to one file and create matching owner and grantee profiles on the target. Quiesce writes for the save. Use an authorized observer with full object-authority visibility and operators with native save, private-authority restore, library creation and batch submission rights. Confirm `QGPL/QBATCH` runs work and that the batch user can read the input and insert a result. [IBM object authorities](https://www.ibm.com/docs/en/i/7.5.0?topic=services-object-privileges-view) · [IBM save and restore security](https://www.ibm.com/docs/en/i/7.5.0?topic=information-saving-resource-security)
2. On a workstation with IBM i Access ODBC, TLS server certificate validation and Python `pyodbc`, set `IBMI_ODBC_CONNECTION` to the source DSN through your credential manager. Run `python ibmi/native.py save SRCSYS PILOTSRC PILOTXFER WAVE1 ./source.json`. The program checks `CURRENT SERVER`, takes an object/owner/public/private authority inventory and source control totals, creates a fresh save file and uses native `SAVLIB PVTAUT(*YES)`. Keep the manifest with the save file. An existing save file is never cleared by the controller.
3. Export `/QSYS.LIB/PILOTXFER.LIB/WAVE1.FILE` in binary mode with an approved IBM i secure file-transfer client, then run the stage/retrieve commands above using `ibmi` as the platform. Verify the SHA-256 against the independent source record. Point the DSN at the target, prepare the target staging library and run `python ibmi/native.py prepare TGTSYS PILOTDST PILOTXFER WAVE1 ./source.json` to create a fresh save file. Transfer the verified bytes in binary mode into that exact file. Review the file contents with `DSPSAVF FILE(PILOTXFER/WAVE1)` before restoring.
4. Run `python ibmi/native.py restore TGTSYS PILOTDST PILOTXFER WAVE1 ./source.json`. Native `RSTLIB` restores into a fresh distinct pilot library with `OPTION(*NEW)`, `ALWOBJDIF(*COMPATIBLE)` and saved private authorities. The controller compares every visible object's type/owner, per-principal authority bits and authorization-list names, checks the two source control totals, then submits a batch job. It waits for a unique target marker and verifies the job's count and total. Preserve the output and job log. A partial restore is left for inspection. Use a fresh target name after reviewing the previous attempt. [IBM library restore](https://www.ibm.com/docs/en/i/7.4.0?topic=information-restoring-libraries)

Run `python tests/check_ibmi.py` for command construction, separate system/library checks, authority drift, visibility and a submitted-batch SQL fixture. The four local tests run the sample SQL and the generated batch query against an in-memory database. Production IBM i ODBC, native save/restore, Skytap entitlements and results from an actual IBM i job remain live acceptance items.

## Verification

Run the two Terraform mock plans and the Bicep snapshot from this directory with `terraform -chdir=terraform test` after initialization and `python tests/check_landing.py` with Bicep on PATH. Use `python tests/check_aix.py` with a POSIX shell, awk and OpenSSL available. Set `POSIX_SHELL` if needed. The local test executes the sample application and inventory script with fixture AIX commands and follows the same reconciliation used by the restore operator. Run `python tests/blob_drill.py <npm-azurite-dir>/dist/src/blob/main.js` using Node.js and Azurite 3.35.0 for a real offline transfer byte, replay and corruption test. The local tests use synthetic images and vendor API payloads. Native source inventory, licensed NIM/Skytap restore and application results from the restored guest are live acceptance items.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
