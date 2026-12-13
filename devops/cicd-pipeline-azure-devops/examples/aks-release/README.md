# Azure Pipelines release to AKS by image digest

The pipeline builds one Linux image per CI run, checks the packaged release marker, pushes the image to a staging Azure Container Registry and publishes its digest with the source commit. Staging deploys that digest and checks the response from the running pod. After staging succeeds, production imports the same manifest from the staging registry, verifies its digest and deploys it. [Architecture Center AKS pipeline](https://learn.microsoft.com/en-us/azure/architecture/guide/aks/aks-cicd-azure-pipelines) · [Import an ACR image by digest](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-import-images)

The application uses an unprivileged web server, a ClusterIP service and a readiness probe. `release.py` records the last healthy image and release as Deployment annotations. A failed rollout or a mismatched HTTP release marker makes the job fail. If there was a healthy release, the script restores its digest and checks its response. On a failed initial installation, it removes the Deployment it just created. Azure Pipelines runs the same release script as the local test.

## Helm delivery

Choose `helm` for the pipeline's `deploymentEngine` parameter to run the microservice release using Helm 3.18.6. The default `manifests` setting retains the existing release process. The Helm path packages one chart per build, sets its app version to the commit and publishes its versioned OCI package to the staging ACR under `charts/release-app`. Both environments deploy the identical archive from the current build's pipeline artifact after verifying its SHA-256 and app version. Production uses the imported image digest in its own registry. [Microservices CI/CD with Azure DevOps and Helm](https://learn.microsoft.com/azure/architecture/microservices/ci-cd-kubernetes)

The namespace-scoped Helm release `release-app-helm` has its own Deployment, Service and release history. A post-install and post-upgrade Job reads the actual response through the Service and checks the expected commit. If readiness or the HTTP gate fails, the atomic upgrade restores the previous release. A failed initial install removes the new Deployment and Service. The chart selector includes the release name, so a separately named preview can run alongside the stable release. Existing manifest deployments use `release-app`. Choose the intended Service when connecting callers.

The build connection needs push access for both the application and chart repositories. In each target namespace, give the Helm deploy connection permission to manage Deployments, Services, Jobs and Helm release Secrets and observe Pods and rollouts. The chart and test Job use no application credentials. Configure environment approvals and exclusive locks in Azure DevOps before promoting to production. Build and deploy use the same Helm version.

## Configure Azure DevOps

1. Create a pipeline using `azure-pipelines.yml` at its current path. For Azure Repos, configure PR build validation on the protected `main` branch. For GitHub, the YAML includes a PR trigger. PR builds test the image locally. Push and deployment steps run on merged `main` builds.
2. Create Azure Resource Manager workload-identity-federated service connections and authorize this pipeline to use them. The YAML defaults to `acr-build`, `aks-staging` and `aks-production`. Select the corresponding names in the template parameters.
3. Create the `aks-staging` and `aks-production` Azure DevOps environments, enable exclusive locks and set production approvals according to your release policy. Queued deployments use sequential locks to prevent concurrent writes to a release.
4. Use the existing staging and production AKS clusters, delivery namespaces and registries. The sample uses classic registry RBAC. The `terraform/` or `bicep/` companion gives each cluster’s **kubelet** identity `AcrPull` on its own registry. In Terraform, supply `targets` keyed by `staging` and `production`, each with `registry_id` and `kubelet_principal_id`. In Bicep, supply the same two keys under `targets`, each with `subscriptionId`, `resourceGroup`, `registry` and `kubeletPrincipalId`. Apply one variant.
5. Give the build connection staging registry read and push access. Give each deploy connection read access to its registry, permission to obtain AKS user credentials, and Kubernetes permissions in its pre-created namespace for Deployments, Services, rollout observation, pod reads and pod exec. The production connection also needs the documented same-tenant ACR import and data-reader permissions on both registries. Private clusters and registries require an agent with network reachability. The Linux agent needs Docker, Bash, Azure CLI, kubectl, kubelogin and Python. [ACR import permissions and networking](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-import-images#import-container-images-from-an-azure-container-registry-in-the-same-microsoft-entra-tenant)
6. Configure the authorized, non-secret variable group `aks-release-targets`.

| Variable | Value |
| --- | --- |
| `stagingRegistry`, `productionRegistry` | Different ACR names |
| `stagingRegistryId` | Full staging ACR resource ID for same-tenant import |
| `stagingCluster`, `productionCluster` | Existing cluster names |
| `stagingClusterGroup`, `productionClusterGroup` | Cluster resource groups |
| `stagingNamespace`, `productionNamespace` | Existing application namespaces |

An approved run reports the image digest and revision actually served by each namespace. Keep previous manifests in the registry for rollback. Configure registry retention, tenant image scanning, monitoring and production approval policies in your environment.

## Local verification

Use Docker, kind, kubectl and Python. The following commands create a disposable cluster and use its explicit kubeconfig. The test pulls the pinned registry, Skopeo and application base images on the first run.

```sh
kind create cluster --name aks-release-proof --kubeconfig /tmp/aks-release-proof.yaml
python tests/verify_release.py --cluster aks-release-proof --kubeconfig /tmp/aks-release-proof.yaml
python tests/verify_release.py --cluster aks-release-proof --kubeconfig /tmp/aks-release-proof.yaml --helm helm
kind delete cluster --name aks-release-proof --kubeconfig /tmp/aks-release-proof.yaml
```

The Helm exercise also publishes and pulls the chart in an actual OCI registry, compares the downloaded chart SHA-256, deploys both versions to two namespaces and tests an altered archive checksum. A second failed upgrade serves the wrong revision despite passing readiness. The post-upgrade Job detects the mismatch and Helm rolls back. The same mismatch during a first installation exercises atomic cleanup.

The test builds each release once, pushes it to an isolated OCI registry, copies it to a second registry with digest preservation and compares the manifest digests. It primes each kind node from the appropriate registry on the private Docker network. Two versions are deployed to two namespaces. A third image omits the readiness file. The test checks the Kubernetes 404 readiness event, the failed staging command, the restored digest and the live response in both namespaces. This exercises the release logic without Azure credentials. Azure DevOps orchestration, Entra federation, ACR import and AKS access require a connected run.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
