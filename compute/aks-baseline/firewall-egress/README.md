# Private AKS with Azure Firewall egress

Deploy one of the two native implementations to create a private AKS cluster in a spoke and control its internet access with Azure Firewall Standard in a peered hub. This companion uses its own resources and state. The AKS platform and workload egress path comes from the Architecture Center design. Ingress, private application registries and delivery pipelines are separate parts of that design. [Use Azure Firewall to help protect an AKS cluster](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/aks-firewall)

The [GPU inference workload](gpu-inference/README.md) adds an optional NVIDIA T4 user pool and a CUDA model service. Its node-driver egress rule is enabled with the pool.

The [Silk Echo inference pilot](silk-echo/README.md) adds a zonal pool and separate SQL paths for the protected source and the inference clone. It verifies clone lineage, scores inventory with ONNX and measures SQL load on both hosts.

| Component | Traffic path |
| --- | --- |
| Private API | AKS manages the private endpoint and private DNS zone. The spoke uses Azure-provided DNS. An operator needs a private route and DNS resolution for the cluster FQDN. |
| Nodes and pods | Azure CNI Overlay translates pod traffic leaving the cluster to a node address in `10.61.1.0/24`. The node subnet sends its default route to the firewall's private IP in the hub. Both peerings allow forwarding. |
| Required platform access | The firewall allows the node subnet to the Microsoft-maintained `AzureKubernetesService` FQDN tag on HTTP 80 and HTTPS 443. This profile uses a newly created Linux cluster in Azure public cloud. Other clouds, cluster add-ons and third-party registries can require additional destinations. |
| Optional workload access | An exact lowercase DNS hostname adds an HTTPS 443 application rule from the node subnet. The list defaults to empty. Azure Firewall denies unmatched internet requests. Applications within the same cluster share the node-level rule. |
| Return traffic and logs | Azure Firewall translates accepted internet traffic to its static public IP and tracks replies back through the peering. A dedicated Log Analytics workspace collects `AZFWApplicationRule` decisions by default. |

The managed tag follows AKS endpoint changes. Before enabling additional features, check their cloud- and region-specific dependencies, including registry redirects. [AKS outbound requirements](https://learn.microsoft.com/en-us/azure/aks/outbound-rules-control-egress) · [Limit AKS egress with Azure Firewall](https://learn.microsoft.com/en-us/azure/aks/limit-egress-traffic)

## Deploy

Choose an isolated Azure public cloud subscription or resource group with capacity for two `Standard_D4s_v5` nodes, Azure Firewall Standard and a Standard public IP. Confirm the hub, spoke, pod and service CIDRs fit the connected network. The deploying identity needs resource creation and role assignment permissions because the cluster identity receives Network Contributor on the spoke and route table. Plan for ongoing firewall, node, public IP and log charges.

From this directory, choose one command sequence. Set `ALLOWED_HOST` to the exact hostname of an HTTPS service you operate, with a health path and a known response. Omit the workload hosts parameter to deploy platform-only egress.

```bash
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="workload_https_hosts=[\"$ALLOWED_HOST\"]" -out=tfplan
terraform -chdir=terraform apply tfplan
```

For Bicep, set `RG` to an isolated resource group in the chosen region. The template runs at resource-group scope.

```bash
az deployment group create -g "$RG" -n aks-firewall-egress \
  --template-file bicep/main.bicep --parameters workloadHttpsHosts="[\"$ALLOWED_HOST\"]"
```

## Verify offline

From the repository root, run both suites. The Terraform plans use a synthetic computed firewall private IP. The Bicep snapshots check the actual firewall reference in the route, both peerings, cluster subnet and identity, default platform rule, optional exact HTTPS rule and diagnostic settings. Invalid host cases exercise input rejection.

```bash
python scripts/audit-terraform.py --root compute/aks-baseline/firewall-egress/terraform --output aks-audit.json
python compute/aks-baseline/firewall-egress/tests/check_egress.py --bicep bicep
```

## Verify a deployed cluster

1. Use the resource group and cluster name from the deployment outputs. From a private client with a route and DNS access to the cluster, obtain credentials using an identity with Azure Kubernetes Service Cluster User Role and namespace access to create and exec into a test pod. Install `kubectl` and `kubelogin`. Check the current context and that both nodes and the system workloads are healthy.

   ```bash
   az aks get-credentials -g "$RG" -n "$CLUSTER"
   kubelogin convert-kubeconfig -l azurecli
   kubectl config current-context
   kubectl get nodes -o wide
   kubectl get pods -n kube-system
   ```

2. Set `TEST_IMAGE` to an approved digest-pinned Linux image with `sleep` and `curl`, available from a registry that the policy permits. Select an existing test namespace in `NS`. Set `DENIED_HOST` to a second HTTPS service you operate that is outside the managed tag and workload list. Verify both health paths respond from an independent client first. Configure the endpoints to record source IP.

   ```bash
   kubectl run -n "$NS" egress-check --image="$TEST_IMAGE" --restart=Never --command -- sleep 900
   kubectl wait -n "$NS" --for=condition=Ready pod/egress-check --timeout=3m
   kubectl exec -n "$NS" egress-check -- curl -sS --max-time 20 -D - -o /dev/null https://mcr.microsoft.com/v2/
   kubectl exec -n "$NS" egress-check -- curl -fsS --max-time 20 "https://$ALLOWED_HOST/health"
   kubectl exec -n "$NS" egress-check -- curl -v --max-time 20 "https://$DENIED_HOST/health"
   kubectl delete -n "$NS" pod egress-check
   ```

3. Expect an HTTP response from MCR, the known payload from the allowed service and a deny or reset for the omitted host. Compare the allowed service's recorded source IP with `firewall_public_ip` (Terraform) or `firewallPublicIp` (Bicep). Receiving the payload and matching the source IP verifies the return path through the firewall. An isolated DNS failure or timeout does not establish a policy decision.

4. With monitoring enabled, substitute the actual hostnames below and query the workspace after ingestion. Confirm the node source address, platform and workload allows, and the omitted host's deny at the probe time. Node readiness, Microsoft-managed tag contents, effective routes and actual firewall decisions require a live deployment. [Azure Firewall application rule log fields](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/azfwapplicationrule)

   ```kusto
   AZFWApplicationRule
   | where TimeGenerated > ago(30m)
   | where Fqdn in~ ("mcr.microsoft.com", "allowed.example.com", "denied.example.com")
   | project TimeGenerated, SourceIp, Fqdn, Action, Rule
   | order by TimeGenerated desc
   ```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.34 | $1,196.47 | $14,357.64 |
| Including example usage | $39.79 | $1,210.31 | $14,523.72 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
