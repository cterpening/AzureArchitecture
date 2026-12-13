# Azure Front Door Standard for static content

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This starter provisions an Azure Front Door Standard profile, endpoint, origin group, origin and HTTPS route. Both Terraform and Bicep support these layouts.

| Layout | Fresh origin | Front Door path and cache |
|---|---|---|
| `blob-website` | LRS StorageV2 with static hosting, `index.html` and `404.html` | All paths go to the storage **website** hostname. The cache key includes the query string. |
| `static-web-app-media` | Static Web App plus a GRS storage account and public-read `media` container | The app has its own hostname. Only `/media/*` on the Front Door hostname goes to the **blob service**. Query strings are ignored for these public media assets. |
| `existing` | A public HTTPS origin hostname supplied by the caller | All paths forward to that origin with caching disabled. An existing generic deployment keeps its profile, endpoint and resource group names. Supply its present origin hostname explicitly when upgrading. |

The edge redirects HTTP requests to HTTPS, forwards over HTTPS, sends the origin's hostname in the Host header, and verifies the origin certificate name. Each layout uses the generated Front Door hostname. [Microsoft origin configuration](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-backend-pool)

## Terraform

From this directory, select **one layout per state**. Use a new workspace or a distinct remote backend key for each deployment. These Bash examples use Terraform's local backend.

```bash
# New storage website
terraform -chdir=terraform init
terraform -chdir=terraform workspace new afd-website-dev
terraform -chdir=terraform plan -out=website.tfplan -var='environment=dev' -var='origin_kind=blob-website'
terraform -chdir=terraform apply website.tfplan
```

```bash
# New Static Web App with separately hosted public media
terraform -chdir=terraform init
terraform -chdir=terraform workspace new afd-media-dev
terraform -chdir=terraform plan -out=media.tfplan -var='environment=dev' -var='origin_kind=static-web-app-media'
terraform -chdir=terraform apply media.tfplan
```

Terraform creates a dedicated resource group per storage layout and environment. The Front Door endpoint name derives from the group ID. Set `endpoint_name` for another available name. New Static Web Apps default to Standard in `eastus2`. Use `static_web_app_sku=Free` or `static_web_app_location` to select another supported SKU or region. Terraform enables profile diagnostics by default. Set `enable_monitoring=false` to omit them or `log_retention_days` to change workspace retention.

## Bicep

Use a dedicated resource group for each layout. From this directory, choose `kind=blob-website` or `kind=static-web-app-media` and run the following Bash commands. The two example groups also keep the Front Door profile separate from an existing classic deployment.

```bash
kind=blob-website
rg="rg-afd-${kind}-dev"
az group create --name "$rg" --location eastus2
az deployment group what-if --resource-group "$rg" --template-file bicep/main.bicep \
  --parameters originKind="$kind" environment=dev
az deployment group create --name frontdoor --resource-group "$rg" --template-file bicep/main.bicep \
  --parameters originKind="$kind" environment=dev
az deployment group show --name frontdoor --resource-group "$rg" --query properties.outputs
```

Bicep accepts `endpointName`, `staticWebAppSku` and `staticWebAppLocation`. Profile diagnostics are opt-in through `enableMonitoring=true` and `logRetentionDays`. The template configures static hosting using the Blob service's management API. [Microsoft Storage API change log](https://learn.microsoft.com/en-us/azure/templates/microsoft.storage/change-log/storageaccounts/blobservices)

## Publish and verify

For Terraform, obtain the storage account and edge hostname with `terraform -chdir=terraform output -raw storage_account_name` and `terraform -chdir=terraform output -raw afd_endpoint_hostname`. For Bicep use the deployment outputs `storageAccountName` and `afdEndpointHostname`. Assign their values to the Bash variables `account` and `edge`. Allow time for Front Door configuration to propagate. The upload commands use an authenticated identity with Storage Blob Data Contributor or equivalent access.

```bash
# blob-website: ./site contains index.html and 404.html
az storage blob upload-batch --auth-mode login --account-name "$account" --destination '$web' --source ./site
curl -I "http://$edge/"
curl --fail -I "https://$edge/index.html"

# static-web-app-media: ./media contains logo.png
az storage blob upload-batch --auth-mode login --account-name "$account" --destination media --source ./media
curl -I "http://$edge/media/logo.png"
curl --fail -I "https://$edge/media/logo.png"
```

For the app-plus-media layout, publish the application using Static Web Apps' deployment workflow. Its hostname is `static_web_app_hostname` in Terraform or `staticWebAppHostname` in Bicep. Set the app's media base URL to `https://<Front Door hostname>/media/`. Use versioned filenames when changing public assets. The blob endpoint and website endpoint are public. Keep private content and signed URLs outside the cached media path. [Deploy to Static Web Apps](https://learn.microsoft.com/en-us/azure/static-web-apps/static-web-apps-cli-deploy) · [Front Door caching](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-caching)

## Stage an existing classic origin

Azure CDN Standard from Microsoft (classic) closed to new profiles and domains on August 15, 2025 and retires September 30, 2027. Keep the classic IaC, Terraform state, and original resource group in place. Choose an unused environment name and group for the staged profile. In a separate Front Door deployment, use the matching storage layout and supply the **existing** origin hostname. Supplying a hostname at initial deployment skips creation of storage, containers and Static Web Apps. Keep that choice for the life of this state. Changing the mode or supplying an external hostname to a state that already owns its origin can plan its removal. [Microsoft CDN retirement and migration](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-cdn-comparison)

Obtain the storage account and group from your existing deployment. Use the website endpoint for the whole-site layout or the blob endpoint for media. These commands read the existing account and preview new Front Door resources from this directory.

```bash
kind=blob-website                          # or static-web-app-media
service=web                                 # use blob for static-web-app-media
rg="rg-afd-${kind}-stage"
origin_url=$(az storage account show --name "$classic_account" --resource-group "$classic_rg" \
  --query "primaryEndpoints.$service" -o tsv)
origin_host=${origin_url#https://}
origin_host=${origin_host%/}

terraform -chdir=terraform init
terraform -chdir=terraform workspace new "afd-stage-$kind"
terraform -chdir=terraform plan -var=environment=stage -var="origin_kind=$kind" -var="existing_origin_host_name=$origin_host" -out=stage.tfplan

# Bicep alternative: use a separate staging group.
az group create --name "$rg" --location eastus2
az deployment group what-if --resource-group "$rg" --template-file bicep/main.bicep \
  --parameters originKind="$kind" environment=stage existingOriginHostName="$origin_host"
```

Use the same parameters for deployment after reviewing the preview. Verify sample content, redirect, origin Host header, cache behavior and any existing rules on the new default hostname. For media, check application URLs for each container or path served by the previous CDN. This starter implements the public `media` container. Inventory custom domains, certificates, rewrite rules and DNS separately. Existing custom-domain cutovers or in-place service migration require a planned ownership and rollback procedure. The Microsoft migration tool offers another path for eligible classic profiles. Reconcile Terraform ownership after migration before applying either configuration. [Microsoft classic CDN migration procedure](https://learn.microsoft.com/en-us/azure/cdn/migrate-tier)

Azure Front Door Standard charges a profile base fee, requests and data transfer. Running both profiles during validation can incur charges for both. Include origin storage, the selected Static Web Apps tier, and optional Log Analytics ingestion and retention in the estimate. [Front Door pricing](https://azure.microsoft.com/en-us/pricing/details/frontdoor/)

## Local checks

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

The Terraform suite exercises fresh and existing origins using a mock provider. The Bicep test compiles the ARM template and checks resource conditions, routing, hostname selection, TLS and diagnostics. Use Terraform 1.11+ for the native tests and a current Bicep CLI for the storage management API.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 6 mock plans run locally. The workload uses [avm-res-cdn-profile 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-cdn-profile/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/azure-front-door-cdn/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cdn/profile 0.20.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cdn/profile/0.20.0/avm/res/cdn/profile). Front Door waits 60 seconds for the origin response when the starter omits the timeout.

## Adopting an existing storage website

The native Terraform starter now manages the index and error documents in `azurerm_storage_account_static_website.origin[0]`. This resource exists only when the starter creates its own blob website. For a website previously configured inline in the storage account, import the existing settings with the account’s ARM ID, then review the plan before applying. [AzureRM static website import](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/storage_account_static_website#import)

```shell
terraform -chdir=terraform import 'azurerm_storage_account_static_website.origin[0]' "/subscriptions/<subscription-id>/resourceGroups/<resource-group>/providers/Microsoft.Storage/storageAccounts/<account-name>"
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.15 | $35.00 | $420.00 |
| Including example usage | $1.64 | $49.74 | $596.82 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
