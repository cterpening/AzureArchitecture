# Prepare Azure Red Hat OpenShift for IBM Maximo Application Suite

This starter provisions the Azure Red Hat OpenShift (ARO) foundation. It provides adjustable worker sizing and an offline check of OpenShift and storage evidence. The MAS operators, licensed applications, database, SSO and recovery configuration still require an installation in the target environment. [Microsoft's Maximo architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/deploy-ibm-maximo-application-suite)

## Choose an installation path

| Path | When it fits | Next action |
| --- | --- | --- |
| Existing ARO | The managed service meets the landing zone and application requirements | Confirm the release, entitlements and prerequisites below, then use IBM's existing-cluster installation procedure. [IBM MAS CLI installation](https://ibm-mas.github.io/cli/guides/install/) |
| IBM Azure Marketplace BYOL | The organization wants IBM-provided Azure automation and holds the relevant licenses | Check that the specific offer supports the MAS release, region and cluster creation or reuse option you need. Existing-cluster eligibility is specific to the offer. [IBM Azure BYOL installation](https://www.ibm.com/docs/en/masv-and-l/cd?topic=imas-installing-byol-maximo-application-suite) |
| Self-managed OpenShift on Azure | Cluster customization or isolation exceeds ARO capabilities | Select installer-provisioned or user-provisioned infrastructure with IBM and Red Hat. A disconnected deployment also needs supported mirrors, catalogs and a verified update path. [Microsoft deployment options](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/deploy-ibm-maximo-application-suite#self-managed-openshift) |

## Gather decisions and evidence

- **Versions and applications.** Select the MAS release, the applications and their dependencies. Save the dated IBM Software Product Compatibility Report (SPCR) for that combination. Cross-check the OpenShift release against Red Hat's lifecycle and ARO support. For a new cluster, run `az aro get-versions --location <region>` to identify installable patches. For an existing cluster, check its running patch and supported lifecycle. An installable-versions list describes new deployments. Align the IBM CLI and operator catalogs with the selected release. [IBM SPCR instructions](https://www.ibm.com/docs/en/masv-and-l/cd?topic=premises-supported-software-versions) · [Red Hat lifecycle](https://access.redhat.com/support/policy/updates/openshift) · [ARO support lifecycle](https://learn.microsoft.com/en-us/azure/openshift/support-lifecycle)
- **Worker sizing.** Use IBM's sizing calculator for the selected applications, workload and deployment mode. For a new cluster, set `worker_count` and `worker_vm_size` in Terraform or `workerCount` and `workerVmSize` in Bicep. The starter defaults to three workers on `Standard_D4s_v3`. Validate regional SKU availability, quota, zone distribution and upgrade capacity. Visual Inspection also needs IBM-supported NVIDIA compute and drivers. Changing the initial worker count or size in this AzureRM resource replaces the cluster. For an installed ARO cluster, plan capacity changes through its compute machine sets. [IBM sizing](https://www.ibm.com/docs/en/masv-and-l/cd?topic=planning-requirements-capacity) · [ARO scaling](https://learn.microsoft.com/en-us/azure/openshift/howto-large-clusters) · [AzureRM 3.117.1 resource](https://registry.terraform.io/providers/hashicorp/azurerm/3.117.1/docs/resources/redhat_openshift_cluster)
- **Network, DNS and identity.** The starter exposes the API and application ingress publicly. Confirm the intended reachability, routes and egress, delegated application domain, wildcard DNS and TLS ownership. Select private ingress and a private admin path where required. Configure MAS SAML with the Entra enterprise application and separately configure OpenShift admin authentication. [Microsoft network and identity design](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/deploy-ibm-maximo-application-suite#authentication)
- **Storage and databases.** Select compatible RWO and RWX classes and the per-application IOPS, throughput, access protocol and backup policy. Microsoft describes Azure Files and alternatives. Choose a database IBM supports for each application, such as Azure SQL Managed Instance where IBM supports SQL Server, or Db2 Warehouse. Azure SQL Database and Azure Cosmos DB are outside this design's supported database choices. Plan MongoDB, any application-specific Kafka dependency, and recovery of both in-cluster and external data. [IBM prerequisites by application](https://www.ibm.com/docs/en/masv-and-l/cd?topic=overview-prerequisite-software) · [Microsoft database design](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/deploy-ibm-maximo-application-suite#database-specifics)
- **Entitlement.** Have the license owner confirm the authorized applications and AppPoints. An entitled IBM ID obtains the registry entitlement key from the IBM Container Software Library. For the IBM CLI path, generate the AppPoint license file in IBM License Key Center before running the installer. Have the required Red Hat pull secret available for the chosen cluster path. Supply these only through the installation environment's protected credential handling. [IBM installation preparation](https://ibm-mas.github.io/cli/guides/install/#preparation)

## Check an existing cluster

From the authorized environment, export a fresh ClusterVersion and two representative PVCs from the **same cluster**. Both claims should belong to the storage test namespace. Set the shell variables to the reviewed patch, context, namespace, claim names and storage classes. Write the files in a temporary working directory outside Git. These read-only commands fetch three individual objects.

```bash
oc --context "$ARO_CONTEXT" get clusterversion version -o json > version.json
oc --context "$ARO_CONTEXT" -n "$PROBE_NS" get pvc "$SINGLE_CLAIM" -o json > single.json
oc --context "$ARO_CONTEXT" -n "$PROBE_NS" get pvc "$SHARED_CLAIM" -o json > shared.json
python "$STARTER/maximo/preflight.py" --version-json version.json --expected-openshift "$APPROVED_PATCH" \
  --namespace "$PROBE_NS" --rwo "$RWO_CLASS" single.json --rwx "$RWX_CLASS" shared.json
```

The check verifies the current observed rollout, both claim bindings, requested and granted access modes, and the selected storage classes. It exits nonzero on a mismatch. A cluster can bind a PVC before any application has mounted it. Verify data access with representative pods, including simultaneous RWX access from different workers, and perform a backup and restore before installing. The offline check trusts the operator's selection of current evidence and patch. [OpenShift ClusterVersion API](https://github.com/openshift/api/blob/master/config/v1/types_cluster_version.go) · [Kubernetes persistent volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/#access-modes)

## Resume installation

Record the chosen IBM catalog and CLI versions, MAS instance and workspace IDs, application selections, license owner, DNS/SSO owner, storage classes, database endpoint and recovery owner. On the prepared cluster, follow IBM's installation workflow with the required admin mode and prerequisites. On completion, verify suite readiness, workspace/application activation, SSO sign-in, a representative application transaction and restore. Keep the deployment receipt with the environment record. [IBM installation workflow](https://ibm-mas.github.io/cli/guides/install/)

For local regression tests run `terraform -chdir=terraform test`, `python bicep/tests/validate.py --bicep bicep` and `python -m unittest discover -s tests -p test_maximo_preflight.py`. The preflight suite uses synthetic API objects. Production support eligibility, licensed installation and live storage I/O require customer evidence.

## Verify an independently restored Maximo Manage workspace

Use a licensed, nonproduction Manage workspace and designated test site. Confirm the release-specific `MXAPIASSET` object structure accepts your account's create and read operations, and record the suite, workspace, Manage, OpenShift and database versions. Create separate, scoped API keys for the source and restored workspaces. The source operator needs create and read access to assets on this site. The recovery operator needs read access only. Inject the relevant key into `MAXIMO_API_KEY` through the local credential store. [IBM Manage REST API and instance-specific OpenAPI](https://developer.ibm.com/apis/catalog/maximo--maximo-manage-rest-api/) · [Manage API keys](https://www.ibm.com/docs/en/masv-and-l/maximo-manage/cd?topic=apis-api-keys)

```bash
python maximo/manage_receipt.py --origin "$SOURCE_MANAGE_ORIGIN" capture \
  --site "$TEST_SITE" --asset "$UNUSED_TEST_ASSET" --marker "$CHANGE_ID" --output source-receipt.json
# After the coordinated backup has been restored to the separate target, use its read-only key.
python maximo/manage_receipt.py --origin "$RESTORED_MANAGE_ORIGIN" verify source-receipt.json
```

The first command creates a designated test asset, reads it back through OSLC and records the UID, site, asset number, description, status and SHA-256. Repeating the same request is idempotent. A different marker on the same asset number aborts without updating it. Perform the application-consistent MAS, database and persistent-storage backup and restore for the installed release. The second command requires a distinct destination origin and verifies the original UID and fields. Use a separate test user to sign in through the actual identity provider and open the same site and asset in the restored Manage UI. Record the SSO event, workspace, backup identifiers, cross-worker storage I/O, restore time and the OSLC receipt. This workflow retains the test record for the customer's normal cleanup. [IBM MAS backup and restore](https://www.ibm.com/docs/en/masv-and-l/cd?topic=suite-backing-up-restoring-mas-cli-utility)

Run `python tests/test_manage_receipt.py` for the local proof. Two HTTP fixtures use independent SQLite databases. The destination initially lacks the asset, then matches it after a database backup and restore. A conflicting source marker, an unauthorized reader and a changed restored status are rejected. Licensed MAS installation, SSO, database and volume recovery still require a customer environment.
