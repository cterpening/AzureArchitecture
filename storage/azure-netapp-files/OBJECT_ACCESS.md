# Read an NFS data product from Microsoft Fabric

This variant exposes a populated subdirectory of the starter’s NFS volume as a **read-only S3-compatible bucket**. A Fabric lakehouse can read the same files through a OneLake shortcut and an existing standard-mode on-premises data gateway. The optional bucket maps object requests to a non-root Unix UID and GID. Source file permissions still apply. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/analytics-netapp-object-api) · [Azure NetApp Files object access](https://learn.microsoft.com/en-us/azure/azure-netapp-files/object-rest-api-introduction)

## Provision in two stages

1. Prepare a dedicated producer host or a network-aligned IPv4 subnet with private routing to the NFS volume. Review the volume plan and the existing NFS clients. The producer setting replaces the entire export policy with **one NFSv3 read/write rule**. Azure's default NFS policy grants read/write and root access to all reachable clients. Apply the first-stage [Terraform inputs](terraform/producer-export.tfvars.example) or [Bicep parameters](bicep/producer-export-example.bicepparam) using your approved host address. Leave the object bucket disabled. On a new volume, temporary root access from a single `/32` host lets an administrator create `/published` and grant the producer Unix identity write access and the bucket identity read and directory traversal access. Leave bootstrap root disabled when the directory already has the necessary permissions. Mount as the producer and write a small approved Parquet file before creating a bucket. [NetApp NFS export permissions](https://learn.microsoft.com/en-us/azure/azure-netapp-files/network-attached-storage-permissions#default-policy-rule-in-azure-netapp-files)
2. Arrange private DNS and routing between the object endpoint and a supported Windows **standard-mode** data gateway in your network. Use the endpoint FQDN as the TLS certificate name and SAN and ensure the gateway trusts its issuing CA. Prepare a Key Vault certificate, a second secret name for the generated bucket credentials, and the service permissions and vault connectivity required by Microsoft. The NetApp resource provider retrieves the certificate and deposits the S3 credential pair in the approved vault. The templates contain vault URIs and names. Give the gateway administrator access to the credentials through your secret-handling process. [Certificate, vault access and bucket setup](https://learn.microsoft.com/en-us/azure/azure-netapp-files/object-rest-api-access-configure)
3. For the second stage, edit the [Terraform](terraform/object-bucket.tfvars.example) or [Bicep](bicep/object-bucket-example.bicepparam) publication inputs. Keep the approved producer CIDR and disable bootstrap root access. The publishing templates require the scoped producer export and refuse to publish with root enabled. Supply the workspace and gateway GUIDs, endpoint, populated directory, non-root UID/GID and both vault references. Deploy the reviewed plan with the same ownership as the volume. The bucket grants read-only access and fails on certificate conflict. [Bucket ARM API](https://learn.microsoft.com/en-us/rest/api/netapp/buckets/create-or-update?view=rest-netapp-2026-08-01)

From the starter root, each of the following pairs previews one infrastructure path and exports its Fabric contract **after deployment**. The Bicep command uses the name of the group deployment that created the bucket.

```powershell
terraform -chdir=terraform plan -var-file=../object-bucket.local.tfvars
terraform -chdir=terraform output -json object_shortcut_contract | Set-Content -Encoding utf8 shortcut.json

az deployment group what-if --resource-group <group> --parameters bicep/object-bucket.local.bicepparam
az deployment group show -g <group> -n <deployment> --query properties.outputs.objectShortcutContract.value -o json | Set-Content -Encoding utf8 shortcut.json
```

## Create the lakehouse shortcut

In Fabric, create an **Amazon S3 compatible** connection using the approved gateway cluster, HTTPS endpoint root and credentials from the vault. Pick an existing lakehouse in the contract’s workspace. The publishing principal needs access to that lakehouse and permission to read and use the connection. The client checks the returned gateway ID, standard gateway connectivity type and endpoint. If Fabric exposes a different connection path representation, inspect the live record before proceeding. [OneLake S3-compatible shortcuts](https://learn.microsoft.com/en-us/fabric/onelake/create-s3-compatible-shortcut) · [Fabric connection API](https://learn.microsoft.com/en-us/rest/api/fabric/core/connections/get-connection)

```powershell
python ../../data/microsoft-fabric-analytics/examples/publish_shortcut.py shortcut.json --lakehouse-id <id> --connection-id <id> --name netapp_published
```

Sign in to Azure CLI in the Fabric tenant before running the command. Review the preview, then repeat it with `--apply`. The client uses Fabric’s create-shortcut API with conflict policy `Abort`. An existing shortcut with the same target is accepted on replay. A different target or a different gateway stops the request. The shortcut targets the root of the **bucket**, which the templates scope to the selected NFS subdirectory. [Shared publisher](../../data/microsoft-fabric-analytics/examples/publish_shortcut.py) · [Fabric shortcut REST API](https://learn.microsoft.com/en-us/rest/api/fabric/core/onelake-shortcuts/create-shortcut)

In a notebook attached to the target lakehouse, read a known fixture through the shortcut and compare its row count and values with the producer’s file. For example, run `spark.read.parquet("Files/netapp_published/acceptance.parquet").show(5)`. Replace the file through the NFS application and verify the lakehouse sees the expected contents after applicable cache refresh. Confirm a user outside the approved consumption group cannot read the data. Semantic models, SQL access to derived Delta tables, Databricks ingestion, gateway installation and downstream AI enrichment belong to the consuming platform team.

## Operate and test

Budget for the NetApp capacity pool, gateway VM, network transfer and Fabric capacity. Rotate the certificate and S3 credentials with the gateway operator. Removing the bucket can interrupt every connection that uses it. For dedicated cleanup, remove the owned shortcut in Fabric first, retire the connection if unused, then preview removal of the bucket. Incremental Bicep deployments leave conditional resources in place when inputs are removed. Preserve the source volume and its data according to the producer’s retention policy. Keep the restricted producer export and root squashing in place until the bucket is confirmed deleted. A later incremental Bicep deployment can omit the bucket from its inputs while the live bucket still exists.

Offline checks cover eight Terraform plans, Bicep snapshots of the file-only volume, producer bootstrap and bucket publication, and negative checks for unrestricted exports and retained root access. The Fabric client separately exercises preview, create, replay, mismatched gateway and conflict behavior against a loopback endpoint. The resource provider’s access to Key Vault, gateway connectivity, TLS, actual NetApp file permissions and Fabric reads need a target environment.

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
python -m unittest discover -s ../../data/microsoft-fabric-analytics/tests -v
```
