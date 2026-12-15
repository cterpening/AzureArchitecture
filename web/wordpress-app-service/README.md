# WordPress on Azure App Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Category:** Web. **Implementation status:** Private App Service and MySQL origin with optional protected Front Door ingress. Both Terraform and Bicep are locally validated.

Run WordPress on a private Linux App Service with Azure Database for MySQL Flexible Server. Both entry points target an existing resource group and use the same WordPress container settings. The private install is suitable for validation before publishing through Front Door. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-app-service) · [Terraform](terraform/main.tf) · [Bicep](bicep/main.bicep) · [Network and credential flow](ARCHITECTURE.md)

| Capability | Default and options |
| --- | --- |
| Application | Dedicated P1v3 Linux plan with one worker and persisted App Service content. The site starts disabled to allow database bootstrap. Set `site_enabled` / `siteEnabled` to start it. Keep one worker for first installation, then increase the worker count. |
| Database | MySQL 8.4 on General Purpose Standard_D2ds_v4, a UTF-8 `wordpress` database and seven-day backups. Retention is configurable. The optional same-zone standby protects against an instance failure. |
| Networking | A VNet with separate App Service integration and private endpoint subnets, private endpoints and linked DNS zones for App Service and MySQL. Both services disable their public network endpoints. Use non-overlapping private IPv4 space of /25 or larger. |
| Publishing | Optional Premium Front Door with Private Link to the app, HTTPS forwarding and a prevention-mode WAF. Admin and login URLs are blocked at the edge unless the client connects from a listed administrative CIDR. Dynamic responses are uncached. |
| Credentials | A dedicated database user for WordPress and a separate site owner. The web app uses its managed identity and Key Vault references for the two runtime secrets. Its role grants are scoped to those secrets. The MySQL bootstrap administrator stays out of application settings. |
| Operations | Ownership, cost center, environment, data classification and deployment tool tags. Supply an existing Log Analytics workspace resource ID to export App Service HTTP requests and container console logs. |

## Prepare the environment

Use a dedicated resource group in a region supporting the selected MySQL compute, App Service plan and, if enabled, Front Door Private Link. Choose a globally unique 3–15 character prefix starting with a lowercase letter and containing only lowercase letters and digits. The operator needs rights to deploy resources, create secret-level role assignments, and approve private endpoint connections.

Create or select a Key Vault using Azure RBAC in that resource group. The vault must be reachable by App Service and by the identity provisioning secrets. For a network-restricted vault, connect its private endpoint to the integration VNet and make the vault hostname resolve privately there. Set `route_all_traffic_via_vnet` / `routeAllTrafficViaVnet` to true. Provide a working outbound route for WordPress downloads and platform dependencies before enabling the site. [Network-restricted Key Vault references](https://learn.microsoft.com/en-us/azure/app-service/app-service-key-vault-references#access-network-restricted-vaults) Create these two enabled secrets using Key Vault's secure entry form or a secret manager. Keep a separate MySQL administrator password in your secret manager.

| Secret | Use |
| --- | --- |
| `wordpress-db-password` | Generate 32–128 random ASCII letters, digits, hyphens or underscores. The bootstrap script installs this value for `wpapp`. |
| `wordpress-admin-password` | Generate a separate random password of at least 32 letters, digits, underscores or hyphens for the first WordPress owner. The pinned image passes this value to its installation command without shell quoting. `admin_user` / `adminUser` and the admin email select that account. Use a login name containing only letters, digits, underscores or hyphens. |

Plan for private operator access to the VNet over peering, VPN or a connected host. Verify the app, SCM and MySQL hostnames resolve through the linked private DNS zones from that host. A DNS zone link applies to a specific VNet. For a peered operator VNet, add a zone link or forward the relevant zones to your Azure DNS resolver. Application settings for WordPress persist some choices on first boot. Decide whether to use Front Door before installation. [WordPress image settings](https://github.com/Azure/wordpress-linux-appservice/blob/main/WordPress/wordpress_application_settings.md) · [Front Door integration](https://github.com/Azure/wordpress-linux-appservice/blob/main/WordPress/wordpress_afd_configuration.md)

## Preview and provision

Pick one entry point per environment. The following PowerShell 7 commands assume an authenticated deployment identity. Supplying passwords through the environment keeps them out of configuration files. Use a fresh terminal or clear the variables after the operation.

**Terraform.** Copy and edit the sample, set the subscription ID and supply the bootstrap password. Terraform 1.11 or newer passes it through an ephemeral variable to AzureRM's write-only field. Increment `mysql_admin_password_version` when rotating it. [Sample inputs](terraform/terraform.tfvars.example)

```powershell
Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_mysql_admin_password = Read-Host 'MySQL bootstrap password' -MaskInput
terraform -chdir=terraform init
terraform -chdir=terraform plan
```

After reviewing the plan, use `terraform -chdir=terraform apply` to provision the resources.

**Bicep.** Edit the sample's subscription ID, resource group and vault name. Its secure parameter references a separate Key Vault secret named `mysql-bootstrap-admin-password`. ARM resolves that reference during deployment. Enable the vault for template deployments and grant the deployment identity `Microsoft.KeyVault/vaults/deploy/action`. The web app's two runtime grants exclude this administrator secret. The template also accepts the secure parameter directly when you use another deployment pipeline. [Sample parameters](bicep/main.bicepparam) · [Key Vault deployment references](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/key-vault-parameter)

```powershell
az deployment group what-if --resource-group rg-wordpress-dev --parameters bicep/main.bicepparam
```

After review, use `az deployment group create` with the same group and parameter file. Record the MySQL and App Service hostnames from the outputs. Terraform returns a null edge hostname and Bicep returns an empty string when Front Door is disabled.

## Initialize WordPress

1. From the connected host, install an Oracle MySQL command-line client supporting `--ssl-mode=VERIFY_IDENTITY` and a trusted CA bundle for Azure MySQL. Use the server's standard hostname from the deployment output so that its certificate matches. Run the bootstrap script and enter the separate MySQL administrator and `wordpress-db-password` values when prompted. It creates or rotates `wpapp`, requires TLS, and grants privileges only on the `wordpress` database. [Bootstrap script](scripts/bootstrap_database.py) · [Azure MySQL TLS guidance](https://learn.microsoft.com/en-us/azure/mysql/flexible-server/security-tls-how-to-connect)

   ```powershell
   python scripts/bootstrap_database.py --host mysql-<prefix>.mysql.database.azure.com --ssl-ca <trusted-ca-bundle-path>
   ```
2. Verify the two App Service Key Vault references resolved. Set `site_enabled = true` or `siteEnabled = true` and redeploy. Allow up to 15 minutes for first installation. Visit the private hostname from the connected host. Sign in, set the site title under **Settings > General**, publish a test post and upload test media. The pinned image initializes the title as **WordPress on Azure**. If you used the earlier starter revision, remove `site_title` from Terraform inputs or `siteTitle` from Bicep parameters. Existing WordPress sites retain the title stored in MySQL.
3. For Front Door, set the edge option and a trusted administrative CIDR before first boot, verify the managed connection targets this profile and app, then approve it on the App Service **Private endpoint connections** page. Wait for propagation. Verify the edge hostname serves the post, HTTPS redirection works, access to the direct app hostname from the internet fails, and administrative paths are reachable only from your configured address. The WAF also restricts `/wp-admin/admin-ajax.php`; test public plugin features before allowing traffic. [Front Door to private App Service](https://learn.microsoft.com/en-us/azure/frontdoor/standard-premium/how-to-enable-private-link-web-app)
4. Restart the site and verify the post and uploaded media remain. Exercise a MySQL point-in-time restore to a separate server and validate the database before redirecting traffic. Database backups cover the database. Arrange and test separate backup of WordPress files and uploads. When rotating `wordpress-db-password`, update the database user with the bootstrap script and refresh the web app's Key Vault references in a maintenance window. Change an already-installed WordPress owner's password through WordPress.

## Image and architecture coverage

Both entry points use `mcr.microsoft.com/appsvc/wordpress-debian-php:8.4_20261119.5.tuxprod`. On December 9, 2026, the recommended PHP 8.4 Debian family was published under this dated build tag. Its Linux/amd64 manifest resolved to `sha256:5217f625eb8d3a4543c5583fd5945e8a01b76d9c22fb2668bf23d437f4258809` and exposed port 80. The floating `8.4` tag returned HTTP 404. Before changing `image_tag` / `imageTag`, check the registry manifest, back up files and database, and test themes and plugins against the new build. [Maintainer's image table](https://github.com/Azure/wordpress-linux-appservice) · [Published registry tags](https://mcr.microsoft.com/v2/appsvc/wordpress-debian-php/tags/list)

The article's Blob Storage media offload and static caching are extensions. This starter serves uploaded files from persistent App Service storage. Customer domains, zone-redundant or cross-region failover, restore automation, application telemetry instrumentation, Redis, deployment slots, NSG rules and custom scaling policies also require separate configuration. The site, plan, MySQL, backups, private endpoints and DNS incur charges even during bootstrap. A standby, additional workers, diagnostic ingestion or a Premium Front Door profile add charges. For cleanup, use `terraform -chdir=terraform destroy` for Terraform resources or remove the dedicated Bicep resources after checking ownership. Preserve the bootstrap vault, its secrets and recovery copies if another service uses them.

## Local verification

From this starter directory, run the following with Terraform and the Bicep CLI on PATH. Native tests use a mocked AzureRM provider, a synthetic subscription and disposable credentials.

```powershell
terraform -chdir=terraform fmt -recursive -check
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
bicep build bicep/main.bicep --stdout | Out-Null
python bicep/tests/validate.py --bicep bicep -v
```

With Docker Engine running Linux containers and OpenSSL on PATH, run this optional first-boot check. It pulls the starter's WordPress image and a pinned MySQL 8.4 image, issues a disposable database certificate, and tests the site on a dedicated Docker network with no published host ports. It removes its containers, network, volume and test certificates on exit. Use `--openssl <path>` if OpenSSL is installed outside PATH.

```powershell
python tests/smoke_wordpress.py app-service
```

December 9, 2026: Terraform 1.13.5 and AzureRM 4.58.0 passed formatting, backend-disabled initialization, validation and all three mock plans. Bicep 0.49.2 compiled the template. Python 3.13.14 passed two deployment snapshot tests and two database bootstrap tests. The bootstrap tests checked SQL scope and credential transport using a mock client. A follow-up local container run installed the pinned Microsoft image against a disposable MySQL 8.4 server using a database-scoped account that required TLS. WordPress verified the site owner password, reported a negotiated SQL TLS cipher, and served a new post over HTTP after restart. Azure Key Vault reference resolution, Azure Private Link approval, DNS propagation and managed database failover still require a sandbox.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/wordpress-app-service/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.46 | $257.26 | $3,087.12 |
| Including example usage | $8.46 | $257.38 | $3,088.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
