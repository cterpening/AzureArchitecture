# A private MongoDB Atlas deployment in Azure

This optional companion supplies a dedicated Atlas source for the [Container Apps mirror job](../examples/atlas-mirror/README.md) and other clients that can route to its Azure virtual network. Both deployment paths create a three-member M10 Azure replica set with cloud backup, point-in-time recovery and termination protection, a regional Atlas Private Link Service, an Azure private endpoint, and its registration with Atlas. [Azure Architecture Center baseline](https://learn.microsoft.com/en-us/azure/architecture/databases/architecture/mongodb-atlas-baseline) · [Atlas private endpoints](https://www.mongodb.com/docs/atlas/security-private-endpoint/)

Use a dedicated, billed Atlas project with an **empty database IP access list**. Create scoped Atlas service-account credentials for cluster and private endpoint administration and authorize the deployment runner for the Atlas Administration API. API caller access and database network access are separate. Also prepare an Azure resource group and a private endpoint subnet in East US 2 or West Europe, plus a client network routed to it. A Container Apps job needs a VNet-integrated environment with this route. Permit DNS SRV lookups and the ports returned for the private endpoint; Atlas can advertise a different port for each member. Configure a dedicated least-privilege Atlas database user with read/write on the acceptance database. Keep workload database credentials separate from Atlas project management credentials. [Atlas Azure region names and availability](https://www.mongodb.com/docs/atlas/reference/microsoft-azure/) · [Atlas connection string options](https://www.mongodb.com/docs/atlas/reference/faq/connection-changes/)

## Terraform

Use the [standalone Terraform root](terraform/main.tf) and independent state. Set provider credentials via the AzureRM and MongoDB Atlas providers' supported authentication mechanisms. The Atlas provider supports service account environment variables `MONGODB_ATLAS_CLIENT_ID` and `MONGODB_ATLAS_CLIENT_SECRET`. Supply the following `settings` fields in a local variables file.

```hcl
settings = {
  project_id     = "<existing 24-hex-character Atlas project ID>"
  cluster_name   = "retail-atlas"
  region         = "eastus2"
  resource_group = "rg-retail-private"
  subnet_id      = "/subscriptions/<subscription>/resourceGroups/rg-retail-private/providers/Microsoft.Network/virtualNetworks/retail/subnets/endpoints"
  environment    = "prod"
  owner          = "retail-platform"
  cost_center    = "retail"
}
```

From `terraform/`, run `terraform init`, review `terraform plan -out=tfplan`, and apply the approved plan. Export `terraform output -json private_link > receipt.json`. The Azure endpoint targets the Atlas-returned Private Link Service ID with a manual connection. Atlas registers the Azure endpoint ARM ID and its real NIC IP. For an existing deployment import both control planes' objects into this state before planning. [Atlas Terraform Private Link registration](https://registry.terraform.io/providers/mongodb/mongodbatlas/latest/docs/resources/privatelink_endpoint_service)

## Bicep and Atlas Administration API

Use the [Bicep deployment](bicep/main.bicep) for the Azure endpoint and [atlas.py](atlas.py) for the partner operations. Install `python -m pip install -r requirements.txt`, sign in to Azure CLI with the intended subscription and grant the runner endpoint creation, subnet join and endpoint/NIC read access. Export the Atlas service account as `ATLAS_CLIENT_ID` and `ATLAS_CLIENT_SECRET` in the local process. The script exchanges them for an OAuth token. It reuses matching resources and checks the cluster configuration and private binding on every run. No Atlas credentials enter ARM or Terraform outputs.

```powershell
python atlas.py prepare --project <project-id> --cluster retail-atlas --region eastus2 --environment prod --owner retail-platform --cost-center retail > atlas-service.json
$service = Get-Content atlas-service.json -Raw | ConvertFrom-Json
$deployment = az deployment group create --resource-group rg-retail-private --template-file bicep/main.bicep --parameters region=$($service.region) clusterName=$($service.cluster) subnetId=$subnetId atlasServiceResourceId=$($service.atlasServiceResourceId) atlasServiceName=$($service.atlasServiceName) environment=prod owner=retail-platform costCenter=retail | ConvertFrom-Json
python atlas.py bind --settings atlas-service.json --endpoint-id $deployment.properties.outputs.endpointId.value > receipt.json
```

Set `$subnetId` to the reviewed existing subnet ARM ID. Azure allocates the address. The bind phase reads its network interface from Azure, checks the referenced service ARM ID and verifies the returned Atlas project binding. Keep the dedicated project and region free of other private endpoint service creation during initial provisioning. A timed-out phase can be retried using the same settings. [Atlas create endpoint service API](https://www.mongodb.com/docs/api/doc/atlas-admin-api-v2/2025-03-12/operation/operation-creategroupprivateendpointendpointservice) · [Atlas register endpoint API](https://www.mongodb.com/docs/api/doc/atlas-admin-api-v2/2025-03-12/operation/operation-creategroupprivateendpointendpointserviceendpoint)

## Verify the deployed database

For either deployment path, use service-account credentials for `python atlas.py discover --receipt receipt.json > dns.json`. Discovery matches Atlas' endpoint-specific SRV URI to the actual Azure endpoint ARM ID and separately returns the standard public URI. Run these checks from two independent network locations. Supply database credentials through `ATLAS_MONGO_USER` and `ATLAS_MONGO_PASSWORD`. Use a new UUID as the run ID for each drill.

1. From the routed client network, run `python verify_client.py --srv <privateSrv> --endpoint-ip <endpointIp> --database retail --run-id <uuid>`. Each advertised SRV target must resolve exclusively to the deployed endpoint address. The client then authenticates with TLS hostname validation, inserts one probe with majority write concern and checks it with a majority read. Repeat with the same UUID and confirm one document in `retail.atlas_private_probe`.
2. From a client **outside the routed network**, with working public DNS and outbound database connectivity independently established, run `python verify_client.py --srv <publicSrv> --expect-public-denial --database retail --run-id <uuid>`. This first verifies public SRV and public IP resolution. A successful public database connection fails the test. Retain the public rejection, outbound connectivity control, Atlas access-list evidence and successful private receipt together. A timeout alone cannot identify where traffic was blocked.
3. Confirm three healthy members in Atlas, inspect the configured backup window and perform an authorized restore into an isolated test cluster. Use your own acceptance objective to measure restore and replica-set failover. Store the chosen private SRV URI with the application user's credentials in the existing [mirror job's Key Vault secret](../examples/atlas-mirror/README.md). Keep the application's existing change-stream role requirements.

The accepted probe leaves one small document per run in the named database. Coordinate removal with the database owner. To retire infrastructure, complete any required final backup, deliberately release Atlas termination protection and remove the endpoint binding before removing the Azure endpoint and Atlas service. Review Atlas backup retention and charges separately.

## Local checks

For endpoint traffic, inspect `PEBytesIn` and `PEBytesOut` in Azure Monitor Metrics. Management operations appear in the Azure activity log. Use Atlas monitoring and project alerts to track database members, connections, storage and backup health. The Azure private endpoint has no workload identity and its traffic metrics do not support export through diagnostic settings. The workload identity and database credential belong to the consuming application. [Azure endpoint schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.network/2024-05-01/privateendpoints) · [Private endpoint metric export support](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-metrics/microsoft-network-privateendpoints-metrics) · [Monitor Atlas clusters](https://www.mongodb.com/docs/atlas/monitor-cluster-performance/)

| Command (from this directory) | Evidence |
| --- | --- |
| `terraform -chdir=terraform init -backend=false`, then `terraform -chdir=terraform test` | The official Atlas and AzureRM provider schemas validate a mocked three-member private cluster, backup settings, the partner service and Azure request. An unsupported region is rejected. |
| `python tests/check_bicep.py --bicep <bicep-executable>` | Both supported regions produce an endpoint request targeting the specified Atlas service and subnet. |
| `python -m unittest discover -s tests -p test_atlas.py` | A stateful Atlas API simulation covers creation, pending/ready states, exact repeated binding, matching connection discovery, a nonempty access list, changed replica configuration, wrong private service and public endpoint address. |
| `python tests/verify.py` | An actual MongoDB server, ephemeral CA and DNS SRV responder run on an isolated Docker network. The client verifies TLS and authenticated write/read twice. A wrong endpoint IP and access to a second database are rejected. A separate internal network cannot open the private MongoDB socket. |

Local verification exercises the database client with one community MongoDB server. Atlas-operated replication, real Azure DNS and partner acceptance, rejection from a public Azure client, and backup restoration require an authorized Atlas project and Azure subscription.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.24 | $7.30 | $87.60 |
| Including example usage | $0.24 | $7.32 | $87.84 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
