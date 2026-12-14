# Cross-region SQL Managed Instance TDE with Managed HSM

This companion provisions two private, zone-redundant SQL managed instances and a customer-managed failover group. Each instance uses its regional user-assigned identity and the same RSA-HSM protector in an activated, multi-region Azure Key Vault Managed HSM pool. Both regions register every retained version before the current protectors are selected. A separate private endpoint and private DNS zone in each region route HSM requests to the pool. Microsoft manages routing between its replicas. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/secure-sql-managed-instance-managed-hardware-security-module) · [Customer-managed TDE requirements](https://learn.microsoft.com/en-us/azure/azure-sql/database/transparent-data-encryption-byok-overview?view=azuresql) · [Managed HSM replication](https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/multi-region-replication)

## Prepare the pair

1. In one subscription, prepare a workload resource group, an existing Log Analytics workspace and two peered regional VNets with nonoverlapping addresses. Each region needs a correctly sized SQL MI subnet delegated to `Microsoft.Sql/managedInstances`, with its NSG, service-aided subnet configuration and route table, and an undelegated private endpoint subnet. Permit MI failover-group replication between the SQL subnets. Link each VNet to its own `privatelink.managedhsm.azure.net` private DNS zone. Keep one authoritative private zone per VNet. Confirm Business Critical Gen5, eight vCores, 256 GB, zone redundancy and capacity are available in both chosen regions. [Prepare SQL MI networking](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/connectivity-architecture-overview?view=azuresql) · [SQL MI failover groups](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/failover-group-sql-mi?view=azuresql)
2. Have the HSM custodians activate the pool, protect its security domain, enable soft delete and purge protection, and extend it to the second region. Wait for both regional provisioning states to report `Succeeded` before changing network settings. The custodian needs an approved private path to its data plane. Disable public network access. Under a dedicated key name, generate a non-exportable 2,048- or 3,072-bit RSA-HSM key permitting get, wrap and unwrap through the assigned role. Retain the versioned URI, and back up the pool and security domain according to the organization's recovery policy. [HSM activation](https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/quick-create-cli) · [Region and private endpoint behavior](https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/multi-region-replication)
3. Choose the Entra DBA group and obtain its object ID. The SQL instances use Entra-only authentication. Grant the directory access needed by their identities to manage the intended database principals. The deployment principal needs rights in the workload group, endpoint subnets, private DNS zones, HSM diagnostic scope and designated Log Analytics workspace. HSM key operations and least-privilege data-plane grants belong to the security owner. [SQL MI with Entra-only authentication](https://learn.microsoft.com/en-us/azure/azure-sql/database/authentication-azure-ad-only-authentication-create-server?view=azuresql) · [Managed HSM local role definitions](https://learn.microsoft.com/en-us/azure/key-vault/managed-hsm/built-in-roles)

## Deploy in two stages

Use [the Terraform inputs](terraform/example.tfvars.json) or [the Bicep inputs](bicep/main.bicepparam). Both examples illustrate the post-rotation state with two versions. For initial provisioning set `bootstrap_version` and `active_version` to the same actual 32-character version and put only that version in `versions`. Replace every example identifier, including the workspace, DNS zone and Entra group IDs. Keep a copy of the Terraform-format settings JSON for the operator checks with either deployment format. The HSM and SQL groups must exist. These templates use a new pair of instances and independent Terraform state.

| Stage | Action |
| --- | --- |
| Check the pool | From the private administration network, run `python hsm_access.py workload.tfvars.json --pool-only`. It reads the live pool, replica states and each retained key's URI, type, size, enabled state, dates and wrapping operations. |
| Prepare identities and networking | With `release=false`, deploy the two user-assigned identities, regional HSM endpoints and zone groups, and the pool's AuditEvent diagnostic setting. Confirm both connections are approved and each regional network resolves the pool's global hostname to its intended private IP. |
| Grant key use | The HSM security owner runs `python hsm_access.py workload.tfvars.json --grant` once. This grants **Managed HSM Crypto Service Encryption User** at `/keys/<key-name>` for each regional identity. Reruns reuse existing grants. After allowing the documented six-minute replication interval, run the command without `--grant` to verify both identities. |
| Release SQL | Keep `release=true` for subsequent deployments. The pair starts with the selected CMK, Entra-only authentication and public data endpoints disabled. The secondary uses the primary's SQL DNS zone. Both register the retained versions, select the same current protector, then join the manual failover group. New databases can be created after the pair is healthy. |

From this directory, preview either implementation. Deploy the reviewed plans through the workload's normal release process. Bicep requires incremental deployment mode. Turning the Terraform release flag off after releasing SQL asks Terraform to remove the instances and registrations. Their lifecycle protection blocks this operation.

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=../workload.tfvars.json -var=release=false
terraform -chdir=terraform plan -var-file=../workload.tfvars.json -var=release=true

# Copy bicep/main.bicepparam to bicep/workload.bicepparam and set the real inputs.
az deployment group what-if -g "$SQL_RG" --parameters bicep/workload.bicepparam
# For the second stage, add "param release = true" to that parameter file and repeat.
```

## Rotate and exercise recovery

Use an approved nonproduction key and database. On the failover group's read/write listener, write a unique witness before rotation. Keep the same receipt UUID for all subsequent reads. The supplied SQL checks the database is fully encrypted and reports its server, database, exact marker, encryption thumbprint and UTC observation time. The runner needs visibility of the encryption DMV and permission to create the isolated witness table on its first write.

```bash
sqlcmd -G -S "$RW_LISTENER" -d "$TEST_DB" -b -i live_receipt.sql -v Mode="write" ReceiptId="$RECEIPT_UUID"
```

1. Create a fresh version of the same HSM key under the custodians' procedure. Add its identifier to `versions`, keep the old `active_version`, run the HSM check and wait for both replicas. Deploy this registration step first. Both instances must retain all keys needed for running databases and retained backups. The templates use operator-controlled rotation with SQL autorotation disabled.
2. Set `active_version` to the newly registered version and deploy again. Compare each instance's `encryptionProtector/current` and matching instance key ARM resource with the expected versioned HSM URI. Run `Mode="read"` on the listener using the same UUID. During and after the change, record observed availability using your application probe.
3. In the approved drill window, confirm the secondary is synchronized. Initiate a **planned, no-data-loss** customer-managed failover and reconnect to the same listener. Repeat the read and record the changed server, original receipt, encryption state and elapsed recovery time. Validate audit records from the HSM for the two SQL identities. Recover a pre-rotation backup into an isolated target retaining access to its original key, and read the same witness. [Failover guidance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/failover-group-sql-mi?view=azuresql) · [Managing TDE protectors](https://learn.microsoft.com/en-us/azure/azure-sql/database/transparent-data-encryption-byok-key-rotation?view=azuresql)

## Local checks

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
python tests/test_access.py
python tests/local_rotation.py --accept-sql-eula
```

The last check starts two disposable SQL Server 2022 Developer containers on an isolated Docker network. It encrypts a real database, changes the certificate protecting its AES-256 database encryption key, exercises the live witness script, writes another transaction, and restores both backups into the other engine. Each restore initially fails with SQL error 33111 until the matching protector is installed. The pre-rotation ledger had 2 rows totaling 200 and the post-rotation ledger had 3 totaling 280. Both independent restores matched their original ordered SHA-256 hashes. This certificate-backed test checks SQL encryption, rotation and recovery locally. Managed HSM access, geo-replication, private DNS, Entra authentication, SQL MI failover timing and hardware-backed rotation require an Azure deployment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.48 | $14.60 | $175.20 |
| Including example usage | $0.48 | $14.64 | $175.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
