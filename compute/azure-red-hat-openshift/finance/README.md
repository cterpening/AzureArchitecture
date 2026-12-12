# Private Azure Red Hat OpenShift for a financial workload

The financial-services profile selects private ARO API and ingress endpoints, FIPS-validated OpenShift modules and user-defined outbound routing at cluster creation. A route table on the master and worker subnets sends default egress to the existing hub firewall. The templates create both VNet peerings and grant the cluster principal and the ARO resource-provider principal Network Contributor on the workload VNet. The payments example runs a private reconciliation service which accepts balanced entries in integer minor units. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aro/azure-redhat-openshift-financial-services-workloads) · [Private ARO deployment](https://learn.microsoft.com/en-us/azure/openshift/howto-create-private-cluster-4x)

## Deploy a new private cluster

Use a new cluster and dedicated state. Changing an existing cluster's FIPS, visibility or routing settings can require replacement. The parent templates retain their public defaults when the financial-services input is omitted. Confirm the selected ARO version is offered in the target region, register the resource providers, and reserve compatible compute capacity. The stock spoke prefix is `10.0.0.0/16`. Check it and the pod and service prefixes against the hub and routes. The deploying principal must be permitted to create the reciprocal peering in the specified hub subscription and both network role assignments in the workload subscription.

Provide the following object as `financial_services` to [Terraform](../terraform/finance.tf) or [AVM Terraform](../AVM_Terraform/finance.tf), or as `financialServices` to [Bicep](../bicep/main.bicep). Obtain the two **object IDs** from the tenant. The base cluster also takes its client ID and secret. Pass the secret through the normal protected deployment input.

```json
{
  "hub_vnet_id": "/subscriptions/<platform-subscription>/resourceGroups/<hub-rg>/providers/Microsoft.Network/virtualNetworks/<hub>",
  "firewall_private_ip": "10.18.0.4",
  "cluster_principal_id": "<cluster-service-principal-object-id>",
  "aro_provider_principal_id": "<ARO-resource-provider-service-principal-object-id>"
}
```

The connectivity team configures ExpressRoute or another approved private access path, internal DNS forwarding, central ingress and the firewall rules required by ARO and Red Hat. Verify API, OAuth, image and application hostnames from the private operator network. Supply a Premium registry with approved private endpoints and admin credentials disabled and a private, RBAC-enabled Premium Key Vault with purge protection. Publish the workload image into the registry and configure the OpenShift service account's approved pull credentials. Set cluster ingress TLS, firewall rules, ARO monitoring and SIEM retention against the institution's control requirements. [ARO egress requirements](https://learn.microsoft.com/en-us/azure/openshift/howto-restrict-egress) · [ARO authentication](https://learn.microsoft.com/en-us/azure/openshift/configure-azure-ad-ui)

Use `az resource show --ids <id> -o json` to export the cluster, spoke VNet, associated route table, Azure Firewall, registry and vault as `cluster.json`, `spoke.json`, `routes.json`, `firewall.json`, `registry.json` and `vault.json`. Export both peering resources as the JSON array `peers.json`. Run `python readiness.py <exports-directory>`. It checks that the same firewall owns the next-hop IP, the peering is connected in both directions and each required PaaS dependency has an approved private endpoint. Validate the effective firewall decisions, private DNS and alert delivery on the deployed site.

## Configure identity and workload boundaries

On the private administrator host, register the single-tenant Entra OAuth application, including its redirect URI `https://oauth-openshift.apps.<cluster-domain>/oauth2callback/finance-entra`. Configure the application to emit the assigned group object IDs and assign the audit and release groups. Prepare the referenced existing `openshift-config` secret with key `clientSecret`. The renderer preserves the other identity providers and the resource version from the current OAuth configuration. Review the differences before replacing the OAuth resource. Confirm the chosen ARO release supports group claim synchronization. Sign in using accounts from each group and verify `oc whoami --show-groups`. [OpenShift OpenID group synchronization](https://docs.redhat.com/en/documentation/openshift_container_platform/4.20/html/authentication_and_authorization/configuring-identity-providers)

```bash
oc get oauth.config.openshift.io cluster -o json > current-oauth.json
python entra.py current-oauth.json --tenant "$TENANT" --client "$OAUTH_APP" --secret-name finance-entra-secret > reviewed-oauth.json
oc diff -f reviewed-oauth.json
# Apply the reviewed resource through the administrator's normal change workflow.
```

Build the [non-root Python runtime](runtime/Dockerfile), publish it to the private registry, and render the sample with its immutable digest. OpenShift's restricted SCC can assign its namespace UID. The pods use a read-only root filesystem, no privilege escalation, no Linux capabilities and no automounted service-account token. The settlement service accepts connections only from `app=settlement-gateway` pods in the `fsi-gateway` project. Limit who can deploy or relabel trusted gateway pods. The reader group may get one named release ConfigMap. The deployment group may get and patch only the named reconciliation deployment. Neither role includes secrets.

```bash
python workload.py --image "$REGISTRY/aro-runtime@$DIGEST" --reader-group "$AUDIT_GROUP" --release-group "$RELEASE_GROUP" > workload.json
oc diff -f workload.json
oc apply -f workload.json
```

The sample exposes a ClusterIP service and uses synthetic accounting entries. Production ingress validation, TLS between workloads, entitlement reviews, policy and audit retention, recovery drills and assessment against the institution's regulatory obligations remain site work.

## Local evidence

```bash
python tests/test_entra.py
python tests/test_readiness.py
terraform -chdir=../terraform test
terraform -chdir=../AVM_Terraform test
python ../bicep/tests/validate.py --bicep bicep
python tests/cluster.py --kubeconfig "$KUBECONFIG" --context kind-fsi --image "$RUNTIME_DIGEST"
```

Run the cluster exercise against an isolated kind cluster with a NetworkPolicy-enforcing CNI and the digest-pinned runtime available to every node. It creates three disposable namespaces and leaves them visible for inspection. The verified run used Kubernetes 1.37 and Calico 3.33.1. The authorized gateway reconciled two entries totaling 12,500 credit minor units, while an unbalanced submission returned HTTP 422. Wrong namespace and wrong pod label each blocked ingress. The reconciliation pod could not open an unauthorized outbound connection to an independently reachable receiver. The Kubernetes API issued five expected group authorization decisions. The local test used the Kubernetes authorizer's group impersonation solely in its disposable cluster. Entra login, the real ARO SCC, FIPS operation and private Azure platform controls need the target tenant.
