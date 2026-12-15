# Moodle on Azure NetApp Files

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Two private Linux VM scale set instances serve one Moodle site behind an existing HTTPS Application Gateway. Each runs the same Moodle image, uses one private MySQL Flexible Server and mounts one NFSv4.1 Azure NetApp Files export. Moodle stores uploaded files in the shared volume and sessions in MySQL. Each node keeps its own disposable local cache. This implements the shared-storage web tier in Microsoft's [Moodle on Azure NetApp Files architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/moodle-azure-netapp-files).

| Entry | Resources or behavior |
| --- | --- |
| [Terraform](terraform/main.tf) · [example inputs](terraform/terraform.tfvars.example) | Existing resource group, new NetApp account with 4 TiB Standard pool and 100 GiB volume, private 32 GiB general-purpose MySQL 8.4 with seven-day backup retention, Moodle database and two Standard_D2s_v5 web instances. |
| [Bicep](bicep/main.bicep) · [example inputs](bicep/example.bicepparam) | Same resources and defaults at resource group scope. The sample references a Key Vault secret for the MySQL bootstrap administrator. |
| [Application image](app/Dockerfile) · [node bootstrap](bootstrap.sh) | PHP Apache serves Moodle from its public document root. Systemd starts the container after the NFS mount, reads the database credential via managed identity, and runs Moodle cron every minute. |

## Test locally

The native entry point pins AzureRM 5.16.0 and reads the NFS endpoint from the volume's `mount_target` block. When upgrading an existing installation, set `ARM_SUBSCRIPTION_ID`, run `terraform init -upgrade` from the Terraform folder, and review a refreshed plan. Confirm the volume ID and the `mount_source` output still identify the same IP and export path before rolling any web nodes. [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation) · [NetApp Volume attributes](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/netapp_volume.html.markdown#attributes-reference)

Use Docker with Linux containers, Python 3.9+, Terraform 1.11.4 or later and Bicep CLI with snapshot support. Terraform 1.11.4 fixed mock plans for write-only fields such as the MySQL administrator password. The first build downloads Moodle, the PHP base, extension installer, Debian packages and the MySQL test image. After those downloads the cross-node test runs in an isolated Docker network. Run these commands in this directory. [Terraform 1.11.4 fixes](https://github.com/hashicorp/terraform/releases/tag/v1.11.4)

```sh
docker build -t moodle-anf:5.3.2 app
python tests/verify_moodle.py
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py
```

The fixture installs Moodle against MySQL, creates a course, issues a short-lived test token, uploads a PNG to the first node's HTTP endpoint and attaches it to the course via Moodle's file API. It stops that node, downloads the file through the second node and checks the bytes, content hash and course metadata. It also checks that a mismatched database certificate is rejected, the service token stays out of Apache's access log, and the Azure startup script refuses a writable local directory where the NFS mount is required. The application uses a shared Docker volume for this test. The test removes its network, containers, temporary credentials and volumes.

The image pins the Moodle 5.3.2 LTS archive and extension installer by SHA-256 and the PHP 8.4 base by digest. The fixture pins the MySQL 8.4 image by digest. The tested runtime was PHP 8.4.28 and MySQL 8.4.13. Debian build dependencies use the configured Bookworm package repositories. Record the built image ID when publishing a gallery version. Review Moodle security releases and rebuild before a new rollout. [Moodle 5.3 requirements](https://moodledev.io/general/releases/5.3) · [Moodle 5.3.2 release](https://moodledev.io/general/releases/5.3/5.3.2) · [Azure MySQL versions](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-supported-versions)

## Prepare the Azure environment

Both templates tag the NetApp account, pool and volume, MySQL server and scale set. Defaults are `Environment=dev`, `Workload=Moodle`, `ManagedBy=Terraform` or `Bicep`, `Owner=unassigned`, `CostCenter=unassigned`, and `DataClassification=Unclassified`. Entries in `tags` override these keys and can add others. Replace the ownership, classification and cost placeholders before creating billable resources.

MySQL workspace export is off by default. To route exportable platform metrics, supply an approved existing Log Analytics workspace ARM ID in `log_analytics_workspace_id` or `logAnalyticsWorkspaceId`. The setting attaches to the MySQL Flexible Server and selects only `AllMetrics`. Query, audit and application logs are excluded. Confirm the live category with `az monitor diagnostic-settings categories list --resource <mysql-server-id>`, set workspace access and retention, and account for ingestion and retention charges. Check an exported metric in the workspace after enabling the setting. [MySQL platform metrics and diagnostic export support](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-metrics/microsoft-dbformysql-flexibleservers-metrics)

1. Select a supported region with NetApp Files quota, MySQL 8.4 and VM capacity. Keep the resource group, scale set and Azure services in that region. Supply a globally available MySQL server name via the name prefix and identify the cost owner. The 4 TiB provisioned pool, database, VM instances, disks and existing gateway incur charges while provisioned.
2. Supply three separate subnets in the same VNet. Delegate the ANF subnet to `Microsoft.Netapp/volumes` and the MySQL subnet to `Microsoft.DBforMySQL/flexibleServers`. Link a private DNS zone ending in `.mysql.database.azure.com` to this VNet. Supply the exact web subnet CIDR for the NFS export. Allow the web nodes to reach the NFS endpoint on TCP 2049, MySQL on 3306, Key Vault on 443 and DNS. Keep the private web port 80 reachable only by your gateway and authorized maintenance hosts. [MySQL private networking](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/concepts-networking-vnet) · [ANF NFS volumes](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-create-volumes)
3. Configure an existing Application Gateway HTTPS listener, host name, certificate and backend pool. Preserve the public Host header when forwarding to port 80 and use a custom probe with that host. Point public DNS at the gateway. Keep the listener in maintenance during installation. Restrict direct access to web nodes because Moodle trusts TLS termination at the gateway.
4. Build a **generalized Linux Compute Gallery image version** with cloud-init, systemd, Docker Engine, nfs-common, curl, jq, util-linux and an up-to-date system CA bundle. Build the included application for the gallery host architecture. Transfer it with `docker save` / `docker load` if using a separate image builder. Run `docker image inspect --format '{{.Id}}' moodle-anf:5.3.2` inside the gallery build VM and pass that immutable ID along with the specific gallery version's ARM ID. The startup command uses `--pull=never`.
5. Prepare a user-assigned managed identity and grant it **Key Vault Secrets User** on the single application password secret. Enable private or permitted network access to that vault for the nodes. Supply its resource ID and client ID, and the **versionless** Azure public-cloud secret URI. Use two separate strong generated credentials for the MySQL bootstrap administrator and database account `moodle`. Keep both in your approved secret store. Terraform takes the admin password as an ephemeral input and passes it to the provider's write-only field. For Bicep, authorize the deployer and vault for ARM template secret retrieval.
6. Replace all sample IDs, SSH public key, placeholder digest and host name. Set the bootstrap host CIDR to the VNet maintenance machine's single private IPv4 `/32` **only for volume preparation**. For Terraform, copy the example to a private `.tfvars` file, supply `TF_VAR_mysql_admin_password` from your secret manager and run `terraform -chdir=terraform plan -var-file=<your-file>`. For Bicep, adapt the sample and run `az deployment group what-if --resource-group <group> --parameters <your-file>.bicepparam`. Review cost and proposed changes before any deployment.

## Initialize a dedicated deployment

1. After an approved deployment, use the `mount_source` Terraform output or `mountSource` Bicep output on the maintenance host. The export must resolve over the private network. As root, mount the export, create Moodle's data directory, and unmount it.

   ```sh
   sudo mkdir -p /mnt/moodle-bootstrap
   sudo mount -t nfs -o vers=4.1,hard,proto=tcp,sec=sys <mount-source> /mnt/moodle-bootstrap
   sudo install -d -o 33 -g 33 -m 0770 /mnt/moodle-bootstrap/data
   sudo umount /mnt/moodle-bootstrap
   ```

   Clear the bootstrap host input (Terraform `null`, Bicep empty string), preview and deploy again. Confirm the export now has just one read/write web-subnet rule with root squashing. NFS AUTH_SYS trusts numeric UIDs on that subnet. Reserve it for trusted web nodes and restrict access accordingly.
2. From a private SQL admin connection using TLS hostname verification, create account `'moodle'@'%'` with the application secret and `REQUIRE SSL`. Grant it `ALL PRIVILEGES ON moodle.*` so Moodle can perform its schema migrations. Use your approved secret injection procedure. Verify the app credential can connect to the returned MySQL FQDN, then close the admin session.
3. On both web nodes run `findmnt --mountpoint /srv/moodledata` and `systemctl status moodle-web`. The startup script checks the NFS filesystem and UID 33 write access before launching Apache. Run Moodle's schema installation **once**, on one node, while the gateway is in maintenance. Use a private administrative shell, disable tracing, and enter a fresh application administrator password. Set a valid public site name and address.

   ```sh
   read -rsp 'Initial Moodle administrator password: ' pw && echo
   printf '%s\n' "$pw" | sudo docker exec -i -u www-data moodle-web sh -ec \
     'read -r pw; exec php admin/cli/install_database.php --agree-license --fullname="Learning site" --shortname=Learning --adminuser=siteadmin --adminemail=admin@example.org --adminpass="$pw"'
   unset pw
   ```

4. Check database TLS, both gateway backends and the two cron timers. Use `sudo docker exec -u www-data moodle-web php admin/cli/checks.php` and inspect `journalctl -u moodle-web -u moodle-cron`. Drain one backend, upload a harmless file to a test course through the other, reverse the drain and download it. Compare its hash before reopening traffic. Live testing covers ANF permissions, identity, certificate chains, DNS, networking and gateway behavior beyond the Docker run.
5. Rotate the app password in MySQL and Key Vault during a coordinated change and restart each web service to read the new secret. Increment `mysql_admin_password_version` when changing the Terraform write-only admin password. For Moodle upgrades, rehearse on a restored clone, coordinate maintenance across both nodes, install the new gallery image/model on both with manual scale set upgrades, and run Moodle's CLI upgrade exactly once before reopening traffic.

## Recovery and teardown

Database backups cover MySQL. Choose and rehearse coordinated ANF snapshots or backups and database recovery points against your retention and recovery objectives. The starter uses a single region and database primary. Zone-redundant MySQL, Redis, cross-region replication, gateway creation and full-scale performance validation remain deployment design choices.

For a dedicated lab, take and verify any required backups, drain the gateway, and confirm the ownership of every planned deletion. Remove the starter's scale set, database/server and ANF volume/pool/account through the owning IaC deployment. Protect shared network, gallery, gateway, vault, identity and resource group. Bicep incremental deployments require explicit resource cleanup. A live Azure deployment and storage failover test require an approved sandbox.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 5 mock plans run locally. The workload uses [avm-res-netapp-netappaccount 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-netapp-netappaccount/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/moodle-netapp-files/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/net-app/net-app-account 0.12.5](https://github.com/Azure/bicep-registry-modules/tree/avm/res/net-app/net-app-account/0.12.5/avm/res/net-app/net-app-account).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $28.69 | $872.67 | $10,471.99 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
