# Deliver a stateful application to AKS on Azure Local

The optional workload provisions an AKS cluster under an existing Azure Local custom location. Three control-plane VMs and two Linux worker VMs join a static logical network. The worker pool carries the `workload=edge` label. Azure Arc installs the Flux extension after the actual cluster instance exists. A namespace-scoped Flux configuration watches a protected Git branch and applies reviewed receipt-service releases. [Azure architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/aks-hybrid-azure-local) · [Microsoft AKS Arc cluster templates](https://github.com/Azure/aksArc/tree/main/deploymentTemplates/aksarc-bicep-azlocal/Cluster)

## Prepare the site

1. Supply a deployed Azure Local cluster, a healthy Arc Resource Bridge, the AKS Arc service, the custom location and an existing **Azure Local** static logical network. The starter's Azure registration alone cannot create physical capacity. Confirm the site has CPU, memory and storage for the five VMs and upgrade surge. Select an offered Kubernetes version with `az aksarc get-versions --custom-location <resource-id>` and confirm the VM SKU at that site.
2. Export the custom location and logical network with `az resource show --ids <resource-id> -o json`. On the exported files run `python check_site.py location.json network.json 10.42.0.70 --reserved 10.42.0.10/32`. Supply any additional occupied or forbidden addresses from IPAM via repeated `--reserved` flags. The checker verifies the provider, provisioning state, site association, static subnet and supplied reservations. Confirm the VIP is free with the network owner, along with node/upgrade address capacity, DNS, routing, and firewall egress to Azure, Git and the registry. [Network requirements](https://learn.microsoft.com/en-us/azure/aks/aksarc/network-system-requirements)
3. Provision the workload cluster. Supply `aks_local` in Terraform or `aksLocal` in Bicep, using the deployment resource group associated with the site. The custom location and network resource IDs identify the actual infrastructure. Complete existing Azure Local registration / state import before deploying the companion against an established site.

```hcl
aks_local = {
  cluster_name       = "east-workloads"
  custom_location_id = "/subscriptions/<subscription>/resourceGroups/site/providers/Microsoft.ExtendedLocation/customLocations/east"
  logical_network_id = "/subscriptions/<subscription>/resourceGroups/site/providers/Microsoft.AzureStackHCI/logicalNetworks/aks"
  control_plane_ip   = "10.42.0.70"
  kubernetes_version = "1.34.4" # Choose a version offered by this site's current release.
  vm_size            = "Standard_A4_v2"
  admin_group_id     = "<cluster-admin Entra group object ID>"
  ssh_public_key     = "<administrator public key>"
  repository         = "https://git.example/operations/edge.git"
  branch             = "main"
  path               = "./release"
  git_secret         = "site-git" # Name of a precreated, read-only Git credential for a private repository.
}
```

Bicep uses `clusterName`, `customLocationId`, `logicalNetworkId`, `controlPlaneIP`, `kubernetesVersion`, `vmSize`, `adminGroupId`, `sshPublicKey`, `repository`, `branch`, `path` and optional `gitSecret`. Keep private Git authentication in a Secret in the `edge-receipts` namespace. A fresh cluster can reconcile a private repository after the operator installs the secret. Configure registry pull access separately, for example through the namespace's default service account and its image pull secret. Use identities with read-only access from the cluster.

## Build and promote a release

Run [the example Azure Pipeline](azure-pipelines.yml) with a registry service connection and its matching hostname. It builds the receipt application, pushes the image, reads the registry digest and publishes the rendered manifests as a reviewed artifact. The standalone invocation is `python release.py ./release registry.example/edge-receipts@sha256:<digest>`. Commit the resulting two files to the path Flux watches and merge through the site's review process. Record the commit, registry digest and Flux applied revision. To roll back application code, revert the release commit and verify the preceding image returns.

The sample runs one StatefulSet replica with a retained ReadWriteOnce disk claim. An HTTP PUT to `/receipts/<id>` persists a short UTF-8 note. Repeating the same request is idempotent. A conflicting note returns HTTP 409. GET returns the saved note and `/release` identifies the image build. The service is cluster-internal. With a single replica, rolling replacement can interrupt traffic temporarily. The application uses the site's default block storage class. Confirm the Azure Local CSI driver, VHDX backing, node placement and attachment after replacement on the physical site. PVC retention protects the claim when scaling or removing the StatefulSet. Namespace or claim deletion still follows the storage class's reclamation policy. [Azure Local CSI disks](https://learn.microsoft.com/en-us/azure/aks/aksarc/container-storage-interface-disks)

## Verify locally

Run `terraform test` in the Terraform folder and `python tests/verify_profile.py --bicep <path>` here for the deployment graph, invalid site configuration and network fixtures. Run the workload rehearsal on a fresh kind cluster with a dedicated kubeconfig, Docker, Git, OpenSSH, Flux and kubectl installed.

```sh
kind create cluster --name edge-proof --kubeconfig /tmp/edge-proof.yaml
flux --kubeconfig /tmp/edge-proof.yaml install --version v2.10.1 --components source-controller,kustomize-controller
kubectl --kubeconfig /tmp/edge-proof.yaml label node edge-proof-control-plane workload=edge
python tests/verify.py --cluster edge-proof --kubeconfig /tmp/edge-proof.yaml
kind delete cluster --name edge-proof --kubeconfig /tmp/edge-proof.yaml
```

The rehearsal runs a disposable read-only SSH Git origin and internal registry on the kind network. Flux deploys two different image digests and reverts to the first one through Git. The service reads the original receipt after each pod replacement, using the same volume. Namespace credentials, local-path storage and a single kind node exercise the application mechanics. Live checks require an Azure Local site, the Arc managed extension, private network routes, a functioning site CSI class, and VM scheduling on physical hosts.
