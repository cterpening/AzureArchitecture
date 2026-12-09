# Blue-green AKS releases with private DNS

The primary cluster is blue and the secondary cluster is green. Each runs its own application release and can use a different Kubernetes patch version. An optional CNAME in an existing Azure Private DNS zone selects the cluster that handles requests to the stable application hostname. The public Traffic Manager profile continues to handle regional DR for clients that use its name. This starter implements the private-facing DNS option in the [Azure Architecture Center guide](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/blue-green-deployment-for-aks).

## Prepare the two clusters

1. Confirm that both clusters have capacity for the application. Terraform provisions the pair. For Bicep, use the existing cluster deployment settings, including `deployClusters=true` when the template manages the pair. Both clusters and their system pools incur charges while they run.
2. To upgrade the standby, query its region with `az aks get-versions --location <region> --output table`. For an existing cluster, inspect its supported upgrade path with `az aks get-upgrades --resource-group <group> --name <cluster> --output table`. Set only the desired pins under `cluster_versions` (Terraform) or `clusterVersions` (Bicep), keyed by `blue` and `green`. Each pin applies to its cluster control plane and system node pool. Preserve the serving cluster's current settings and review the standby upgrade separately from the routing change. Omitting both pins keeps the supported regional default at cluster creation. [AKS version support](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions)
3. Provide a distinct internal ingress endpoint in each region and the two corresponding private target DNS records. The stable alias belongs in a private zone resolvable by the clients and release runner. Link the required VNets or configure private DNS forwarding, and confirm connectivity to both ingress endpoints over port 443. [Azure Private DNS network links](https://learn.microsoft.com/en-us/azure/dns/private-dns-virtual-network-links)
4. Deploy the application, configuration and credentials to both clusters. The example below is stateless. For a stateful application, test both versions against the same data contract, synchronize required writes and verify recovery before promotion. Each cluster's ingress needs a trusted certificate covering the stable name and its own target name.

Run these examples from this starter's directory. Set `BLUE_CONTEXT` and `GREEN_CONTEXT` to the intended kubectl contexts. Use the same namespace on both clusters.

```bash
kubectl --context "$BLUE_CONTEXT" create namespace release-lab
kubectl --context "$GREEN_CONTEXT" create namespace release-lab
kubectl --context "$BLUE_CONTEXT" -n release-lab apply -k examples/blue-green/blue
kubectl --context "$GREEN_CONTEXT" -n release-lab apply -k examples/blue-green/green
kubectl --context "$BLUE_CONTEXT" -n release-lab rollout status deployment/release-check
kubectl --context "$GREEN_CONTEXT" -n release-lab rollout status deployment/release-check
```

Each overlay serves two replicas behind a ClusterIP Service. The readiness endpoint returns `{"ready":true}`. The release endpoint identifies `blue/v1` or `green/v2`. Each release gets a content-hashed ConfigMap, so a release identifier change rolls out a new pod template. For a real application, implement these endpoints using dependency readiness and the application's immutable build identity.

Copy [the ingress manifest](examples/blue-green/ingress.example.yaml) once per cluster. Set the installed internal ingress class, existing TLS secret, stable application hostname and that cluster's target hostname. Both names must reach the same Service on that cluster. Apply the customized manifests to the `release-lab` namespace on their respective contexts. The internal ingress controller, load balancers, target records, certificates and VNet links are operator-provided.

## Verify, promote and roll back

Copy [the route settings](examples/blue-green/route.example.json) to a working file, here named `route.json`. Use an unused non-apex record label for the initial alias or reconcile the existing record with your chosen IaC state. Use one IaC owner and serialize routing changes. Keep the environment's release inputs with the rest of its deployment configuration.

The release gate connects directly to the proposed target on port 443. It verifies TLS with the runner’s trusted roots and checks both `/health` and `/release` twice, once with the target hostname and once with the stable name as TLS SNI and HTTP Host. A successful run emits deployment parameters. A failure exits nonzero. The gate can therefore validate the stable ingress rule before changing DNS. Use the gate from the client network, immediately before each preview.

| Operation | Gate arguments | Expected change |
| --- | --- | --- |
| Establish the initial route | `--to blue --expect-release v1` | Create the stable CNAME pointing to the blue target |
| Promote the candidate | `--to green --expect-release v2` | Change the same CNAME to the green target |
| Roll back after promotion | `--to blue --expect-release v1` | Change the CNAME back to the still-running blue target |

For Terraform, include the same environment variables file used for the existing stack. In this shell example, the plan runs only when the check produces fresh parameters.

```bash
python examples/blue-green/release.py --route route.json --to green --expect-release v2 --format terraform > candidate.tfvars.json &&
  terraform -chdir=terraform plan -var-file=../environment.tfvars -var-file=../candidate.tfvars.json -out=release.tfplan
```

Inspect the saved plan with `terraform -chdir=terraform show release.tfplan`. For a switch between existing releases, expect one in-place CNAME target update. Investigate any cluster replacement, role change or unrelated change before applying. Apply the reviewed plan with `terraform -chdir=terraform apply release.tfplan`. Persist the selected routing inputs in the environment configuration for subsequent runs. Omitting the configured alias from a later Terraform plan schedules record deletion.

For Bicep, supply the existing deployment's full parameter file first. The generated parameter file adds the DNS selection. Use the same group and parameters when applying the reviewed change in incremental mode. The deploying identity needs permission for the deployment and record update in the DNS resource group.

```bash
python examples/blue-green/release.py --route route.json --to green --expect-release v2 --format bicep > candidate.parameters.json &&
  az deployment group what-if -g "$RESOURCE_GROUP" -f bicep/main.bicep -p @environment.parameters.json @candidate.parameters.json
# After reviewing the what-if
az deployment group create -g "$RESOURCE_GROUP" -f bicep/main.bicep -p @environment.parameters.json @candidate.parameters.json --mode Incremental
```

After each change, resolve the stable name from the client network and fetch `https://<stable-name>/release`. Allow for the 30-second DNS TTL, client caches and existing connections. Monitor application errors and latency on both clusters. Rollback uses the same gate and change procedure with blue's current release identifier. Keep blue healthy through the rollback window and retain its application data compatibility. Any cluster retirement is a separate operational decision.

## Local checks

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
python -m unittest discover -s tests -p test_release.py
```

The Terraform and Bicep suites exercise the default configuration, independent cluster/pool versions and both CNAME targets while checking public DR priorities. The release unit tests cover unhealthy responses, incorrect releases, wrong slots, bad target names and a broken stable-host rule.

For the workload smoke test, create two disposable clusters, install the respective overlays as above and provide a separate kubeconfig for each. The command uses `kubectl` and OpenSSL. The kubeconfig contexts need read access to the cluster version and the Kubernetes Service proxy.

```bash
python tests/check_blue_green_clusters.py --blue blue.kubeconfig --green green.kubeconfig
```

On December 9, 2026, this test exercised blue on Kubernetes v1.35.8 and green on v1.36.4 using kind. Both Services had two ready backends. A local TLS listener forwarded requests to the real Kubernetes Services, checked SNI and Host, and served blue → green → blue to the release gate. The check rejected a wrong release and a certificate name mismatch. Both ingress manifests also passed their clusters' server-side dry run. Azure Private DNS propagation, ingress controller reconciliation, live AKS upgrades and subscription-specific permissions require an Azure environment.
