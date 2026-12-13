# AKS baseline on Azure Local

Deploy a locally hosted Kubernetes cluster through an existing Azure Local custom location and Arc resource bridge. The Azure-side connected cluster uses a system-assigned identity and Microsoft Entra authorization. Its provisioned cluster instance creates three or five control-plane VMs, at least three Linux workers and a Calico overlay on the supplied static logical network. [Azure Architecture Center baseline](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/aks-baseline)

## Physical and cloud prerequisites

The site needs a supported Azure Local release (23H2 or later), a healthy registered physical cluster, working resource bridge and custom location, Azure Local logical network and an eligible storage path. Confirm CPU, memory, storage and enough capacity to keep quorum and workloads available during host maintenance. List the Kubernetes versions and VM sizes available in that particular location; use the exact supported version in the inputs. The starter uses `Standard_A4_v2` control and worker VMs. [Azure Local cluster creation](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/aks-create-clusters-cli)

Use spare addresses in the same Layer 2 segment as the nodes. In the example /24, the control-plane VIP is `.8`, the app service pool is `.193–.222`, and the VM DHCP/static allocation range must exclude those addresses. The pod range is `10.244.0.0/16`. The preflight also excludes the standard Kubernetes service range `10.96.0.0/12`. Export the actual Azure Local logical network by its resource ID and run the preflight against your edited inputs. It checks the site association, static VM pool, required capacity, overlap and gateway addresses. Confirm unused addresses with site IPAM and the network administrator, including layer-2 advertisements and firewall reachability. [Azure Local IP planning](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/hyperconverged/aks-hci-ip-address-planning)

The operator needs permission to provision an AKS Arc cluster in the custom location, configure cluster extensions, assign roles and assign the cluster-scoped policy. Register the Azure Local, Kubernetes, Hybrid Container Service, Extended Location, Kubernetes Configuration, Kubernetes Runtime, Policy Insights, Insights and Operational Insights providers that the deployment uses. Obtain the Kubernetes Runtime service principal **object ID for this tenant** from the administrator. The Arc Networking extension uses this ID. Verify required Azure endpoints, container registries and the Git host are reachable from the site. [MetalLB extension installation](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/hyperconverged/deploy-load-balancer-cli)

## Deployment

Copy and edit `example.tfvars.json`. Supply the full custom location and logical network IDs, subnet, supported Kubernetes version, real Entra administrator group and Kubernetes Runtime principal IDs, your OpenSSH public key and a reachable HTTPS Git repository containing the workload. Pin a published commit SHA with the `workload/` folder in it. The supplied Flux configuration uses a read-only public source. For a private repository, configure the Flux local secret reference and provision a repository-specific credential through your approved secrets process before deployment.

```powershell
az resource show --ids <logical-network-resource-id> --output json > logical-network.json
python preflight.py logical-network.json example.tfvars.json
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=../example.tfvars.json -out=baseline.tfplan
terraform -chdir=terraform apply baseline.tfplan
```

Alternatively deploy Bicep into a new resource group in the same region as the Azure Local instance. `bicep/example.bicepparam` reads the edited example inputs. Run `az deployment group what-if --resource-group <group> --parameters bicep/example.bicepparam`, then `az deployment group create` with those arguments. For five control planes or additional workers, set `control_planes` / `worker_count` for Terraform or `controlPlanes` / `workerCount` for Bicep.

## What runs

- Azure Arc gives the specified Entra group the cluster-user and cluster-admin roles at this cluster only. Members can open an authenticated Arc proxy session with `az connectedk8s proxy --resource-group <group> --name <name>`.
- The managed MetalLB extension and Kubernetes Runtime address pool advertise selected LoadBalancer services over ARP. The app's public-facing service label matches this pool. The web replicas reach the private store through a ClusterIP service. Calico denies other access to the store. The service exposes a synthetic installation identifier, and its sample endpoint is intended for the site LAN.
- Flux reconciles the pinned commit. Two unprivileged front ends spread across workers. A disruption budget keeps at least one available during voluntary eviction. A persistent volume retains the store's identifier when the store pod restarts. The workload uses the site's default StorageClass; verify it is the intended Azure Local CSI class and validate data recovery from physical storage failure.
- The Azure Policy extension enforces the built-in policy against privileged containers in the workload namespace. Kubernetes restricted Pod Security Admission also applies. Resource-specific Kubernetes API-server and administrative audit logs go to the regional Log Analytics workspace, and Container Insights collects cluster telemetry.
- Review Defender for Containers subscription coverage and deployment, workload identity support for the selected local release, certificate rotation, offline backups, storage replication, and recovery from physical host loss with the site team. The included application uses local persistent data and requires no Azure data-plane credentials.

## Verification

Run `terraform test` in `terraform/` and `python tests/check_deployment.py --bicep <bicep>`. The checks cover two control-plane sizes, incorrect quorum/network/revision inputs, control and service IP reservations, identity and scoped RBAC, managed extensions, the policy assignment and Flux.

The Kubernetes test uses a dedicated kind cluster, three local containers for Kubernetes nodes, upstream Calico and MetalLB, and real Flux controllers. It needs Docker, Python with PyYAML, kubectl, kind v0.33.0, Flux CLI v2.10.1, Git and OpenSSH. Use a fresh cluster name and dedicated kubeconfig. The setup verifies the downloaded Calico and MetalLB manifests and loads pinned images.

```powershell
python tests/prepare_lab.py --cluster local-aks-test --kubeconfig ./local-aks.kubeconfig --cache ./fixture-cache
python tests/exercise.py --cluster local-aks-test --kubeconfig ./local-aks.kubeconfig
kind delete cluster --name local-aks-test
```

The test checks commit-pinned reconciliation, repair of replica drift, a request from outside Kubernetes to the advertised Layer 2 address, denial from an unauthorized pod, restricted pod admission, a voluntary eviction, and persistence after a storage pod replacement. It uses a read-only SSH Git fixture and node-local test storage. On the registered Azure Local cluster verify Hyper-V anti-affinity, quorum during physical host maintenance, real CSI volume remount and restore, Entra role admission, managed Arc extensions, DCR/log ingestion, Azure Policy compliance and service reachability from another LAN host.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
