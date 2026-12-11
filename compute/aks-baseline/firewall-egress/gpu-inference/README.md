# Run a CUDA inference service on AKS

The optional T4 user pool runs an internal PyTorch service. A fixed two-layer XOR model takes two binary inputs and evaluates both layers on CUDA. It returns the device name and prediction. The service checks all four model outputs before accepting traffic. [GPU workloads on AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-gpu/gpu-aks)

## Deploy the pool

Follow the [private cluster deployment guide](../README.md). Enable `enable_gpu_inference` in Terraform or `enableGpuInference` in Bicep. Confirm the region has `Standard_NC4as_T4_v3` capacity and the subscription has quota for that VM family. The feature adds one billed Ubuntu user node, sets the AKS GPU driver to `Install` and enables HTTPS to the three documented GPU driver endpoints. Existing CPU-only deployments default to zero GPU nodes. [GPU node setup](https://learn.microsoft.com/en-us/azure/aks/use-nvidia-gpu) · [GPU driver egress](https://learn.microsoft.com/en-us/azure/aks/outbound-rules-control-egress#gpu-enabled-aks-clusters-required-fqdn--application-rules)

The pool uses the label `accelerator=nvidia-gpu` and the taint `nvidia.com/gpu=true:NoSchedule`. A device-plugin DaemonSet registers GPUs with kubelet. Both the plugin and service select only labeled Linux nodes and tolerate that taint. Each inference pod requests and limits one `nvidia.com/gpu`. The single-replica Deployment releases its GPU before replacing a pod.

## Make the images reachable

The manifests pin NVIDIA's device plugin and PyTorch's CUDA runtime by digest. For the firewall-restricted cluster, mirror those two digests into an Azure Container Registry you control. Grant the cluster's kubelet identity pull access, using the role applicable to the registry's permissions mode. For a public registry endpoint, supply its login hostname and regional dedicated data endpoint hostnames as `workload_https_hosts` or `workloadHttpsHosts`. For a private endpoint, verify the spoke's private DNS and connectivity. [ACR network endpoints](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-firewall-access-rules) · [AKS and ACR permissions](https://learn.microsoft.com/en-us/azure/aks/cluster-container-registry-integration)

Create a Kustomize overlay adjacent to this directory. Use the digests reported by the mirror, preserving the source image content. For example:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources: [../gpu-inference]
images:
  - name: nvcr.io/nvidia/k8s-device-plugin
    newName: example.azurecr.io/nvidia/k8s-device-plugin
    digest: sha256:2d16df5f3f12081b4bd6b317cf697e5c7a195c53cec7e0bab756db02a06b985c
  - name: docker.io/pytorch/pytorch
    newName: example.azurecr.io/pytorch/pytorch
    digest: sha256:4ec910830ec6c3b837d5621b6f995a31638d3b0824bf0ed4fcaeba7dd4f89b48
```

## Verify on the cluster

Use the private client and AKS credentials from the parent guide. The operator needs access to create the namespace, plugin, service and model Deployment. The plugin needs access to the kubelet device-plugin socket on the selected GPU nodes. On a cluster already running a supported NVIDIA device plugin, keep that installation and omit `plugin.yaml` from your workload deployment.

```bash
kubectl apply -k "$GPU_OVERLAY"
kubectl -n gpu-inference rollout status daemonset/nvidia-device-plugin --timeout=10m
kubectl get nodes -l accelerator=nvidia-gpu -o custom-columns='NAME:.metadata.name,GPU:.status.allocatable.nvidia\.com/gpu'
kubectl -n gpu-inference rollout status deployment/xor-model --timeout=15m
kubectl -n gpu-inference get pods -o wide
kubectl -n gpu-inference port-forward service/xor-model 8080:80
```

In a second terminal, exercise the service through the loopback port. The checker verifies readiness, all four predictions (`0, 1, 1, 0`), consistent hardware identity and HTTP 400 for three invalid requests. Only the ClusterIP service is created in Azure.

```bash
python check_service.py --url http://127.0.0.1:8080
```

## Reproduce the local checks

The [infrastructure tests](../README.md#verify-offline) check both CPU-only and opt-in T4 deployments and their firewall rules. This scheduling test runs the actual Kubernetes scheduler against a synthetic node in a disposable kind cluster. It checks insufficient GPU capacity, correct placement and taint rejection. The fixture advertises capacity without running a kubelet or driver.

```bash
kind create cluster --name inference-check --kubeconfig "$KUBECONFIG_FILE"
python check_scheduling.py --kubeconfig "$KUBECONFIG_FILE" --context kind-inference-check
kind delete cluster --name inference-check --kubeconfig "$KUBECONFIG_FILE"
```

On a host with NVIDIA hardware and Docker GPU support, run the exact model and image directly. This checks CUDA inference independently of AKS provisioning.

```bash
docker run --rm --gpus all --user 10001:10001 --read-only --tmpfs /tmp -e HOME=/tmp \
  --mount "type=bind,source=$PWD,target=/model,readonly" \
  docker.io/pytorch/pytorch:2.10.0-cuda12.6-cudnn9-runtime@sha256:4ec910830ec6c3b837d5621b6f995a31638d3b0824bf0ed4fcaeba7dd4f89b48 \
  python -B /model/model.py --self-test
```

Regional availability, node driver installation, kubelet device registration, registry access through the target firewall and the complete AKS-serving path need a deployment with GPU quota.
