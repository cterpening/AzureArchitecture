# Portable dispatch across connected and intermittently connected sites

One [Radius application](app.bicep) runs an identical field-service dispatch image at both sites. Each Radius environment registers a different default Terraform recipe for the Redis protocol. The connected recipe binds a platform-owned journal by DNS and port. The edge recipe binds the journal in the application's Kubernetes namespace. Radius injects the connection into the unchanged container. An optional Arc Flux profile delivers environment and application manifests from a pinned Git revision. [Microsoft adaptive apps architecture](https://learn.microsoft.com/azure/architecture/solution-ideas/articles/adaptive-apps)

## Operations during a disconnect

`POST /events` accepts an immutable event ID, the prior event ID, a work order and its new status. Each site atomically records the event digest, advances that order's head and enqueues locally authored changes. An empty prior ID creates an order. Reusing an event ID with different data or advancing from a stale head returns HTTP 409. Redis and Valkey must provide durable persistence for operational use.

The edge can continue to write when the connected journal is unavailable. After reconnection, [relay.py](relay.py) sends queued events in predecessor order. The receiver accepts an exact replay after a lost acknowledgement and rejects a competing head. The relay acknowledges the matching digest, keeps any conflicting change in the local outbox and returns its ID for a dispatcher to review. The dispatcher compares the two order heads and retains the conflict record as evidence before authorizing a correcting event. The relay makes a single pass over its snapshot. Invoke it again to pick up new work or to retry a transport failure.

## Build a release

Use Radius CLI 0.63.0, the release's Bicep 0.46.1 compiler, Kubernetes and Python with PyYAML. The application uses the `Applications.*@2023-10-01-preview` contract shown in Microsoft's article. Radius 0.63.0 emits a deprecation warning for these resource types. Retest a move to the `Radius.*` recipe-pack contract before changing versions. [Radius release](https://github.com/radius-project/radius/releases/tag/v0.63.0)

1. Install the Radius control plane in each approved cluster. Provision the target journal, persistent storage, backup policy, TLS and trusted CAs. Supply the site's approved service-to-service authentication through its private platform binding or identity-aware proxy. The dispatch API and relay require private ingress and workload authorization for mutation, import and acknowledgement. The sample returns an internal ClusterIP service. Publish a registry image digest for the [Dockerfile](Dockerfile).
2. Package [recipes/connected/main.tf](recipes/connected/main.tf) and [recipes/edge/main.tf](recipes/edge/main.tf) as separate ZIP archives with `main.tf` at the archive root. Publish immutable, checksum-verified HTTPS URLs to a registry accessible to that site's Radius control plane. For a disconnected site, mirror the recipe, image and necessary control-plane components locally. Provision a durable Redis-compatible endpoint named `site-journal.<site>.svc.cluster.local` on port 6379 for the edge recipe. The connected recipe accepts the operator's private host and port. Both [Terraform recipe contracts](recipes/) have offline plan tests.
3. For each site, create the Radius resource group and the three Kubernetes namespaces `<site>`, `<site>-runtime` and `<site>-delivery`. Grant the platform's Radius controller only its approved deployment access. Select that site's Radius workspace for manifest compilation. Run [release.py](release.py) to render two `radapp.io/v1alpha3` DeploymentTemplate resources with the target group and parameters. Supply `--host` and `--port` only for the connected recipe. The production release enables TLS for the journal and requires a container digest.
4. Place the generated `platform` and `application` directories underneath the site's reviewed Git release path. Supply `adaptive_delivery` (Terraform) or `adaptiveDelivery` (Bicep) with `repository`, `commit`, `path` and `namespace`. The profile uses a public HTTPS Git repository with a full 40-character commit ID. Use a repository approved for publishing these nonsecret deployment settings. Keep private credentials in the site platform. Set the delivery namespace to `<site>-delivery`. Arc reconciles platform configuration first and preserves resources when manifests disappear. Confirm both Flux kustomizations, the Radius deployment status and an application health/read/write trace at the intended site.

```console
python release.py --site plant-west --recipe-url https://recipes.example/edge-v1.zip --image registry.example/dispatch@sha256:<digest> --config /path/to/site/rad.yaml --bicep /path/to/bicep --output releases/plant-west
kubectl kustomize releases/plant-west/platform
kubectl kustomize releases/plant-west/application
python relay.py https://approved-edge-endpoint.example https://approved-connected-endpoint.example
```

## Local acceptance

Use a fresh, disposable kind cluster on Linux Docker for each full run. The proof does real Radius deployments. It uses two namespaces on one cluster with separate Redis and Valkey journals on persistent claims. The private disposable fixture uses plaintext and contains synthetic work orders. Actual Azure Arc registration, TLS/identity policies, cache failover and physically independent or sovereign sites require a deployment in the intended environment.

```powershell
$cluster = 'adaptive-proof'
$scratch = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ([guid]::NewGuid().ToString()))
$env:KUBECONFIG = Join-Path $scratch.FullName 'kubeconfig'
$radConfig = Join-Path $scratch.FullName 'rad.yaml'
kind create cluster --name $cluster --kubeconfig $env:KUBECONFIG
rad install kubernetes --kubecontext "kind-$cluster" --config $radConfig --set dashboard.enabled=false
rad workspace create kubernetes adaptive --context "kind-$cluster" --config $radConfig
python tests/verify.py --cluster $cluster --kubeconfig $env:KUBECONFIG --config $radConfig --kind (Get-Command kind).Source --rad (Get-Command rad).Source --bicep (Get-Command bicep).Source
kind delete cluster --name $cluster --kubeconfig $env:KUBECONFIG
python tests/check_profile.py --bicep bicep
```

The test stops the connected journal, writes three events at the edge, restarts the edge journal and application, then reconnects. It drops one receipt before reimporting the event, forwards the two compatible changes, keeps one conflicting order pending and checks the completed work order on both sites.
