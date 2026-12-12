# Restore a PostgreSQL ledger from either regional backup

Two Linux staging VMs independently take PostgreSQL logical backups onto their protected data disks. Each VM has an Azure VM Backup policy and Recovery Services vault in its own region and subscription. A separate security subscription owns a regional Resource Guard for each vault. The vault operator groups are distinct. The capture host needs read access to PostgreSQL and its own disk. It needs no vault or guard permissions. [Azure Backup architecture](https://learn.microsoft.com/en-us/azure/architecture/security/ransomware-resilient-backup-architecture/) · [Resource Guard setup](https://learn.microsoft.com/en-us/azure/backup/enable-multi-user-authorization-quickstart)

## Configure the two workflows

1. Provision two Linux staging VMs with separate private connectivity to the source, durable encrypted data disks and read-only database credentials. Use different accounts per region. Include all tables, sequences and large objects that belong to the application. Verify restore ownership and extensions in the recovery environment. The supplied workflow captures one PostgreSQL database per invocation.
2. Have the security team deploy [guard.bicep](guard.bicep) once per region in its security subscription. Set the vault provisioning identity for that region and grant it Reader on the guard. Keep permissions that authorize protected operations with a separate security group. Review inherited subscription and management-group roles, emergency access and activation procedures. [Multi-user authorization](https://learn.microsoft.com/en-us/azure/backup/multi-user-authorization)
3. Populate [topology.example.json](topology.example.json) with the two vault subscriptions, regional staging VMs, operator groups and guard IDs. Generate the paired input files with `python profiles.py topology.json out`. For authenticated read-only confirmation of the four existing resources, add `--check-azure`. The generator rejects a shared region, vault subscription, operator group or guard.
4. Use the starter's Terraform or Bicep, including the AVM variants, for each regional vault. For Terraform, use an independently initialized backend/state per regional vault, select its subscription through `ARM_SUBSCRIPTION_ID` and plan with the corresponding `-var-file=out/primary.tfvars.json` or secondary file. For Bicep, select the matching subscription and vault resource group with `az deployment group what-if --subscription <regional-subscription> --resource-group <vault-group> --template-file bicep/main.bicep --parameters @out/primary.parameters.json`. Review the regional vault, daily policy, one enrolled VM, diagnostics, guard association and vault-scoped Backup Operator assignment in each plan.
5. Install [capture.py](capture.py) and PostgreSQL client tools on both staging VMs. Use a separate scheduler, read-only libpq service definition and protected password file on each VM. For example, schedule `PGSERVICE=ledger python3 capture.py /mnt/backup` before each regional VM backup. A complete directory contains a PostgreSQL custom archive and a checksum receipt. A partial capture stays hidden from restore selection. Alert separately on stale completions, free disk space, failed regional vault jobs and missing recovery points. Size and prune staging disks according to local policy after confirming recovery-point retention.
6. Each profile enables vault immutability for policy validation, 30 daily points, weekly/monthly retention and soft delete. After the owner verifies coverage and completes a representative Azure restore, `lockAfterTest: true` plans permanent locking for that vault. Locking is irreversible. Review group scope and actual Azure MUA behavior independently in both subscriptions. [Immutable vault operations](https://learn.microsoft.com/en-us/azure/backup/backup-azure-immutable-vault-concept)

## Restore and validate

Select a completed recovery point before the incident cutoff. Use an isolated recovery resource group, VNet and credentials. Restore the chosen regional VM's disks there. Select a complete capture directory, recompute its archive SHA-256 and compare it with the receipt. Restore into an empty database with `pg_restore --exit-on-error --single-transaction --no-owner --no-privileges --dbname <isolated-db> database.dump`. Independently reconcile a canonical ordered business export and totals against the owner's trusted preincident record. A newer capture can contain incorrect business data and still have a valid archive checksum. Record the recovery point, cutoff, recovered application watermark and elapsed time.

Repeat using the other regional vault while the primary source and first vault are unavailable. For live acceptance, check both hosted vault job IDs, actual lock and soft-delete state, security-team authorization, disk restore isolation, application-owner validation and the measured RPO/RTO before reconnecting the workload.

## Reproduce locally

From this directory run:

```sh
python -m pip install boto3
docker build -t backup-drill-pg:local -f tests/Dockerfile .
python tests/exercise_restore.py
python tests/check_profiles.py --bicep bicep
python tests/check_profiles.py --bicep bicep --variant AVM_Bicep
```

The drill creates a PostgreSQL ledger and two independent capture clients with read-only database logins. A pair of real, separately credentialed S3-compatible stores enforces 30-day compliance retention on each object version. A second capture includes an ordinary fixture correction. Each restore selects a pre-cutoff version, checks its archive and reconciles the resulting rows in a fresh PostgreSQL container with networking disabled. The drill shuts down the source and then the first store. Only synthetic data enters these disposable containers. Local object locking verifies the recovery procedure. Azure vault retention, multi-user authorization and regional availability require the live checks above.
