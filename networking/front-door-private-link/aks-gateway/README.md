# Front Door Premium with a private AKS origin

Front Door terminates public HTTPS, applies a prevention-mode WAF, then establishes a separate HTTPS connection over its managed private endpoint to an internal AKS load balancer. Envoy Gateway validates a third certificate when forwarding requests to the catalog service. The AKS API server is private. A NAT gateway provides node egress. [Architecture Center design](https://learn.microsoft.com/azure/architecture/example-scenario/aks-front-door/aks-front-door), [AKS internal load balancers and Private Link Service](https://learn.microsoft.com/azure/aks/internal-lb), [Front Door private origins](https://learn.microsoft.com/azure/frontdoor/private-link)

## Deploy

1. Choose a region that supports AKS API Server VNet Integration and Front Door Private Link, and allocate the example's non-overlapping address ranges. Deploy [cluster Terraform](cluster/terraform/main.tf) with an Entra administrator group object ID in `admin_group_id`, or deploy [cluster Bicep](cluster/bicep/main.bicep) into a resource group with `adminGroupId`. The cluster identity receives Network Contributor on its VNet. The deploying identity needs permission to create that assignment. Use separate Terraform state for cluster and edge.
2. From a runner that can reach the private API and resolve its DNS name, obtain AKS credentials and install Envoy Gateway **v1.10.1** with its Gateway API CRDs. Prepare the listener's publicly trusted certificate and full chain for a dedicated origin hostname. Prepare a separate workload certificate for `workload.app-origin.svc.cluster.local` and its issuing CA. The chart uses secrets and a CA ConfigMap in the application namespace. Rotate those materials through your certificate management system.

   ```bash
   kubectl apply --server-side -f https://github.com/envoyproxy/gateway/releases/download/v1.10.1/install.yaml
   kubectl rollout status -n envoy-gateway-system deployment/envoy-gateway
   kubectl create ns app-origin
   kubectl -n app-origin create secret tls origin-listener-tls --cert=origin-fullchain.pem --key=origin.key
   kubectl -n app-origin create secret tls workload-tls --cert=workload-fullchain.pem --key=workload.key
   kubectl -n app-origin create configmap workload-ca --from-file=ca.crt=workload-ca.pem
   helm upgrade --install origin ./chart -n app-origin \
     --set-string originHostname="$ORIGIN_HOST",privateLinkServiceName="$PLS_NAME"
   kubectl -n app-origin wait gateway/origin --for=condition=Programmed --timeout=10m
   ```

3. Set `PLS_NAME` from the cluster's `pls_name` or `plsName` output before installing the chart. AKS creates the internal load balancer and Private Link Service (PLS) in the node resource group. Inspect the generated Azure PLS and compare its ID with the cluster's expected PLS ID. The chart restricts the listener source range to the PLS NAT subnet. The service allows cross-subscription discovery and requires explicit private endpoint approval.

   ```bash
   NODE_RG=$(az aks show -g "$CLUSTER_RG" -n "$CLUSTER" --query nodeResourceGroup -o tsv)
   PLS_ID=$(az network private-link-service show -g "$NODE_RG" -n "$PLS_NAME" --query id -o tsv)
   ```

4. Deploy [edge Terraform](edge/terraform/main.tf) or [edge Bicep](edge/bicep/main.bicep) with the observed PLS ID, cluster region, origin hostname, public listener hostname and a user-assigned managed identity with read access to the public listener certificate in Key Vault. Terraform accepts the versionless HTTPS certificate URI under `/certificates/`. Bicep accepts the ARM resource ID of the backing Key Vault secret under `/secrets/`. Publish the domain validation TXT record when requested and point the public hostname's CNAME to the edge endpoint. Approve the pending private endpoint on the PLS after correlating the intended Front Door deployment and request through the Azure control plane. Request text alone does not establish the requester's identity.
5. Request `https://<public-host>/catalog` for the catalog response and `/waf-check` for the WAF denial. Confirm successful HTTPS HEAD probes on `/health` and check access, probe and WAF logs in the edge Log Analytics workspace. The route is bound to the public custom domain. The origin is private and the gateway accepts the dedicated origin hostname. This single-region example has one origin and provides no regional failover target. Remove the edge deployment first, then uninstall the workload chart and release the AKS cluster resources.

## Verify locally

Run `terraform init` and `terraform test` in each Terraform root. With Bicep CLI, Helm and Python with PyYAML, run `python tests/check_origin.py` from this directory. The checks evaluate both Bicep graphs, validate their shared PLS ID, exercise rejected parameters and render the Helm chart.

Install Envoy Gateway v1.10.1 into a disposable kind cluster with a dedicated kubeconfig and an unused `app-origin` namespace. Add `--kind-kubeconfig <file>` to the Python check. Pass `--openssl`, `--bicep` or `--helm` for tool locations when needed. The fixture creates three independent certificate authorities and runs the chart's listener, backend TLS policy and workload. It exercises a valid catalog request, untrusted certificates, mismatched origin/backend names, unavailable replicas and recovery. A local HTTPS edge adapter exercises the expected probe and WAF path. Azure-managed WAF evaluation, PLS provisioning and approval, public DNS, certificate access and diagnostic ingestion require a live deployment. Delete the disposable cluster after the test.
