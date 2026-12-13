# WordPress on Azure Kubernetes Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

**Category:** Web. **Implementation status:** WordPress workload and private MySQL dependencies for an existing AKS platform. Both Terraform and Bicep are locally validated.

Deploy a private WordPress workload onto an existing Linux AKS cluster. Terraform or Bicep provisions a MySQL Flexible Server, its database and private endpoint, a workload identity and secret-level access to Key Vault. A shared renderer produces the Kubernetes resources for either implementation. [Topology and ownership](ARCHITECTURE.md) · [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-container) · [Terraform](terraform/main.tf) · [Bicep](bicep/main.bicep) · [Kubernetes definitions](kubernetes/workload.yaml)

| Component | Provisioned behavior |
| --- | --- |
| Database and DNS | MySQL 8.4 General Purpose, a 32 GiB disk, the `wordpress` database, seven-day backups and a private endpoint in a supplied subnet. A new private DNS zone is linked to the endpoint VNet by default. An existing linked MySQL zone, same-zone standby, longer backups and export of metrics to an existing workspace are configurable. |
| Identity | A federated identity binds the exact AKS issuer to the `wordpress` service account in the `wordpress` namespace. The identity can read only the database password and a shared signing secret. WordPress reads mounted files through the Azure Key Vault Secrets Store CSI provider. Each replica derives the same eight distinct signing keys and salts. |
| Shared content | A 100 GiB ReadWriteMany PVC requests an Azure NetApp Files volume through an existing Trident StorageClass. Uploads persist on NFS. Core, themes and plugins come from the image and are updated by rolling out a new image. |
| Traffic and capacity | The first deployment uses one pod, ClusterIP, startup/readiness/liveness probes and an ingress-deny NetworkPolicy. An optional TLS Ingress admits traffic from one named controller namespace. An optional CPU-based HPA scales the Deployment up to a chosen replica count. |
| Image | The default WordPress 7.2.0 Apache/PHP 8.4 image is pinned by verified OCI index digest. The renderer accepts a digest-pinned private ACR mirror or a derived immutable image with approved plugins. |

## Platform prerequisites

1. Use an AKS cluster with OIDC issuer, workload identity, an enforcing NetworkPolicy implementation, and the Azure Key Vault Secrets Store CSI driver/provider enabled. For autoscaling, the cluster also needs the resource metrics API. Retrieve the issuer from the live cluster using `az aks show --resource-group <cluster-rg> --name <cluster> --query oidcIssuerProfile.issuerUrl -o tsv`. Verify the workload identity settings before deployment. The existing AKS baseline and workload identity starters provide platform references. [AKS baseline](../../compute/aks-baseline/README.md) · [AKS workload identity](../../compute/aks-workload-identity/README.md) · [Key Vault CSI with workload identity](https://learn.microsoft.com/en-us/azure/aks/csi-secrets-store-identity-access)
2. Use a reachable private endpoint subnet and a region supporting the MySQL SKU and any standby. The AKS nodes, pods and database bootstrap host must resolve the normal MySQL hostname to the endpoint address. If the endpoint subnet is in a peered VNet, link the zone to the AKS VNet as well or configure DNS forwarding to its resolver. Peering alone does not make a zone link available to clients. If the cluster already uses `privatelink.mysql.database.azure.com`, supply the existing zone ID and confirm its links or DNS forwarding. Provide an Azure RBAC Key Vault in the target workload resource group, reachable from AKS over your private network. The deployer needs rights to create resources and scoped role assignments.
3. Install and configure NetApp Trident with an `azure-netapp-files` NFS backend, capacity pool and delegated subnet reachable by AKS. Select a StorageClass linked to that backend. For a cluster with the backend already configured, a cluster administrator can review and apply the included StorageClass. It retains the backing volume when the PVC is deleted. Confirm the NFS export and UNIX permissions permit Apache UID/GID 33 to write uploads. Ensure other cluster workloads have only the access intended for that volume. [StorageClass example](kubernetes/anf-storageclass.example.yaml) · [Trident ANF backend configuration](https://docs.netapp.com/us-en/trident/trident-use/anf-examples.html) · [Azure NetApp Files starter](../../storage/azure-netapp-files/README.md)
4. Create three separate secrets in the workload vault. `mysql-bootstrap-password` is a strong MySQL administrator credential used at provisioning. `wordpress-db-password` is a random 32–128 character string of ASCII letters, digits, underscores or hyphens. `wordpress-signing-secret` is an independent, high-entropy random value of at least 32 bytes. Enter secrets through a secure secret-management client. The workload identity receives access to the latter two. Rotating the signing secret invalidates existing login cookies. Coordinate database password rotation with the SQL user, CSI mount refresh and running pods.
5. Reserve a DNS hostname for the site's HTTPS URL. To open ingress later, use a trusted internal ingress controller, its namespace and an existing matching Kubernetes TLS secret in `wordpress`. Restrict who can create pods or workloads in that controller namespace and use a cluster network policy implementation that preserves its pod identity. The stock Apache image starts as root and runs its HTTP workers as UID 33. Check your pod admission settings before using it. When using custom images, grant the AKS kubelet identity pull access to the private registry and verify its private DNS and network reachability.

## Provision Azure dependencies

Choose a dedicated workload group and a globally unique 3–15 character lowercase alphanumeric prefix starting with a letter. Both implementations use the same output fields. Use a different prefix or group if the App Service WordPress starter already uses one.

**Terraform** requires version 1.11 or later for its ephemeral MySQL password and write-only AzureRM field. Copy and edit the sample before running the following commands in PowerShell 7. After reviewing the plan, run `terraform -chdir=terraform apply`. Increment `mysql_admin_password_version` for a credential rotation. [Sample inputs](terraform/terraform.tfvars.example)

```powershell
Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_mysql_admin_password = Read-Host 'MySQL bootstrap password' -MaskInput
terraform -chdir=terraform init
terraform -chdir=terraform plan
# After the reviewed apply
terraform -chdir=terraform output -json workload | Set-Content outputs.json -Encoding utf8
```

**Bicep** uses an ARM Key Vault reference for `mysqlAdminPassword`. Replace the example subscription, vault, group, subnet and issuer with the actual values. Enable Key Vault template deployment and grant the deployer `Microsoft.KeyVault/vaults/deploy/action` for this reference. Preview the deployment before creating it. [Sample parameters](bicep/main.bicepparam)

```powershell
az deployment group what-if --resource-group rg-wordpress-aks --parameters bicep/main.bicepparam
az deployment group create --resource-group rg-wordpress-aks --name wordpress-aks --parameters bicep/main.bicepparam
az deployment group show --resource-group rg-wordpress-aks --name wordpress-aks --query properties.outputs.workload.value -o json | Set-Content outputs.json -Encoding utf8
```

From a host connected to private MySQL, use the shared bootstrap helper and a trusted CA bundle with an Oracle MySQL command-line client. Enter the separate administrator and database-password secret values. The helper creates or rotates the `wpapp` user, requires a TLS connection, and grants privileges scoped to the `wordpress` database. [Database bootstrap helper](../wordpress-app-service/scripts/bootstrap_database.py)

```powershell
$dbHost = (Get-Content outputs.json -Raw | ConvertFrom-Json).mysqlHost
python ../wordpress-app-service/scripts/bootstrap_database.py --host $dbHost --ssl-ca <trusted-ca-bundle-path>
```

## Install the site and open private ingress

Run these commands from the starter directory using an authorized Kubernetes context. Initially no Ingress is created, and the NetworkPolicy denies pod ingress. The bootstrap helper uses Kubernetes exec so that a browser cannot claim the installation first.

```powershell
python -m pip install -r requirements.txt
$context = '<expected-aks-context>'
$site = 'https://wp.example.com'
python render.py --outputs outputs.json --storage-class wordpress-anf --site-url $site | Set-Content site.json -Encoding utf8
kubectl --context $context apply -f site.json
kubectl --context $context -n wordpress get pod,pvc,service
python scripts/install.py --context $context --title 'Example site' --user siteowner --email siteowner@example.com
```

Wait for the PVC to bind and the container to start before running the installer. The installer prompts for the WordPress owner password, sends it over stdin and skips an existing installation. If a pod cannot start, inspect its events, the CSI provider, the Trident backend and private DNS. Readiness also depends on the database login. Once the site is initialized, provision the private TLS secret and the matching DNS entry and render the published configuration.

```powershell
python render.py --outputs outputs.json --storage-class wordpress-anf --site-url $site --ingress-class <private-class> --ingress-namespace <controller-namespace> --tls-secret <site-tls-secret> --max-replicas 4 | Set-Content site.json -Encoding utf8
kubectl --context $context apply -f site.json
kubectl --context $context -n wordpress rollout status deployment/wordpress
```

The published configuration allows ingress only from the controller namespace. Verify TLS, site-owner login and a test post. Upload media, scale to two pods and confirm the same media and login survive a pod replacement. Check pod CPU metrics and test the HPA under controlled load. Confirm MySQL TLS and the private IP resolution from a connected workload. When turning an option off, explicitly remove any existing HPA or Ingress after reviewing its owner. Applying a smaller manifest leaves previously created objects in the cluster. Rolling out a changed PHP ConfigMap mounted with `subPath` requires a pod restart.

## Coverage, cost and recovery

This starter consumes the cluster, CSI installation, Azure NetApp Files capacity pool and Key Vault so it can share an existing platform. The article's public Front Door Premium/WAF, Private Link service to the internal load balancer, Azure Managed Redis, private registry infrastructure and multiregion replication are separate platform components. The provided Ingress can use an existing internal controller. Public publication requires its own protected edge and origin approval.

MySQL, backup retention, an optional standby and metrics export, private networking, AKS compute and NetApp Files capacity can incur charges. The initial PVC can allocate a real 100 GiB volume. For recovery, pair MySQL point-in-time restore with volume snapshots or backups, and test that uploads match their database records on a separate site. For teardown, protect the data first, review the StorageClass reclaim policy and remove workload-owned namespaced objects. Check retained volumes with the storage owner. Destroy the Terraform-owned resources or remove Bicep-created resources from the dedicated group after confirming ownership. Preserve any shared Key Vault, DNS zone, cluster or platform storage.

## Local verification

```powershell
terraform -chdir=terraform fmt -recursive -check
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
bicep build bicep/main.bicep --stdout | Out-Null
bicep build-params bicep/main.bicepparam --stdout | Out-Null
python bicep/tests/validate.py --bicep bicep -v
python -m pip install -r tests/requirements.txt
python -m unittest discover -s tests -v
php -l kubernetes/wp-config.php
php -l scripts/install.php
```

With Docker Engine running Linux containers and OpenSSL on PATH, run this optional first-boot check. It pulls the starter's WordPress image and a pinned MySQL 8.4 image, issues a disposable database certificate, and tests the site on a dedicated Docker network with no published host ports. It removes its containers, network, volume and test certificates on exit. Use `--openssl <path>` if OpenSSL is installed outside PATH.

```powershell
python ../wordpress-app-service/tests/smoke_wordpress.py aks
```

December 9, 2026. Terraform 1.13.5 and AzureRM 4.58.0 passed three mock plans. Bicep 0.49.2 compiled the template and sample and passed both deployment snapshots. The offline workload tests validate native objects against strict Kubernetes 1.36 schemas and check CSI object references, private ingress, shared storage, federated identity and repeatable output. PHP 8.4.28 passed syntax checks for the configuration and installer. The Docker registry returned the official image's OCI index digest shown in the manifest, including a Linux/amd64 image. A local Docker test installed the pinned WordPress image against MySQL 8.4 over TLS using database-scoped credentials and simulated CSI-mounted files. The installer handled a second invocation, WordPress verified the owner password, and a newly created post was served over HTTP after a container restart. Live Azure provisioning, CSI mounts, Kubernetes admission, private ingress and managed failover still require a sandbox. [Official WordPress image](https://hub.docker.com/_/wordpress)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-res-dbformysql-flexibleserver 0.1.9](https://registry.terraform.io/modules/Azure/avm-res-dbformysql-flexibleserver/azurerm/0.1.9). After initialization, run `python scripts/avm_terraform_plans.py web/wordpress-aks/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The original creates private MySQL 8.4 without changing Microsoft Defender enrollment. Releases supporting this version always write the Advanced Threat Protection child, enabling paid protection or explicitly disabling it. None of the 26 published releases supports both this MySQL contract and leaving Defender unmanaged. The original deploys no AKS cluster or NetApp volume. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/db-for-my-sql/flexible-server/0.11.2/avm/res/db-for-my-sql/flexible-server/main.bicep) · [Source 2](https://github.com/Azure/bicep-registry-modules/blob/avm/res/db-for-my-sql/flexible-server/0.5.0/avm/res/db-for-my-sql/flexible-server/main.bicep) · [Source 3](https://mcr.microsoft.com/v2/bicep/avm/res/db-for-my-sql/flexible-server/tags/list)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.36 | $132.63 | $1,591.56 |
| Including example usage | $4.36 | $132.69 | $1,592.28 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
