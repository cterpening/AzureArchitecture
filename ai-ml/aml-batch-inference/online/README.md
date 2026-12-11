# Private Azure Machine Learning online inference on AKS

This deployment adds the Azure Machine Learning inference extension to an existing AKS cluster. Its router uses an internal Azure Load Balancer and a certificate for the private scoring FQDN. A shared Azure ML registry holds digest-pinned scoring environments and versioned model assets. Two Kubernetes online deployments support promotion and rollback with a fixed scoring request. [Microsoft baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-azure-machine-learning-inference)

## Prepare an inference environment

1. Provide private AKS, a dedicated inference namespace, the Azure ML workspace, a shared Azure ML registry, ACR, private DNS and a runner with network access to these services. Isolate Stage and Prod in separate subscriptions, clusters and workspaces. Use the starter's batch resources where needed, or an existing inference workspace. Apply the organization's workspace private endpoints and egress controls. The new extension configures inference ingress on AKS.
2. Create a Kubernetes secret in the `azureml` namespace containing `cert.pem` and `key.pem` for the scoring FQDN. Supply `online_inference` in Terraform/AVM Terraform with `cluster_resource_group`, `cluster_name`, `private_fqdn`, `tls_secret`. Bicep/AVM Bicep accepts `onlineInference` with `clusterResourceGroup`, `clusterName`, `privateFqdn`, `tlsSecret`. Adopt an existing extension before applying to a cluster that already runs Azure ML. Resolve the private FQDN to the internal router IP and verify certificate trust from the runner and API gateway. [Extension and certificate configuration](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-deploy-kubernetes-extension)
3. Attach the cluster as Kubernetes compute with the intended namespace. Confirm the workspace identity's permissions in the cluster resource group before and after attach. Create the target namespace and define the instance type used for inference according to your cluster's CPU/memory policy. The cluster identity needs rights to pull the environment image and read the registered model. [Attach Kubernetes compute](https://learn.microsoft.com/en-us/azure/machine-learning/how-to-attach-kubernetes-to-workspace)
4. Build [Dockerfile](Dockerfile) for the node architecture, push to ACR and record its manifest digest in `IMAGE_DIGEST` as `registry/repository@sha256:...`. Prepare and freeze a single release. The example fits two linear power calibrations to small known datasets. Both stages use the identical environment ID, model ID and SHA-256. Render the environment-specific endpoint/compute names separately for each workspace, keeping registry and image constant.

```sh
az ml compute attach --resource-group "$RG" --workspace-name "$WS" --type Kubernetes --name "$COMPUTE" --resource-id "$AKS_ID" --identity-type SystemAssigned --namespace "$SCORING_NAMESPACE"
python assets.py --output release --registry "$REGISTRY" --image "$IMAGE_DIGEST" --endpoint "$ENDPOINT" --compute "$COMPUTE" --instance-type "$INSTANCE_TYPE"
az ml environment create --registry-name "$REGISTRY" --file release/environment.json
az ml model create --registry-name "$REGISTRY" --file release/asset-1.json
az ml model create --registry-name "$REGISTRY" --file release/asset-2.json
```

Publish from the model release identity. Use version 1 and 2 only for a new demonstration registry or unused model name. Keep model version content immutable. Score at Dev/Stage first and retain the last validated deployment for rollback.

## Release and roll back

```sh
az ml online-endpoint create --resource-group "$RG" --workspace-name "$WS" --file release/endpoint.json
az ml online-deployment create --resource-group "$RG" --workspace-name "$WS" --file release/blue.json --all-traffic
az ml online-deployment create --resource-group "$RG" --workspace-name "$WS" --file release/green.json
python shift.py --resource-group "$RG" --workspace "$WS" --endpoint "$ENDPOINT" --target green --request release/request.json
python shift.py --resource-group "$RG" --workspace "$WS" --endpoint "$ENDPOINT" --target blue --request release/request.json
```

The model mount is read-only and the container checks its expected digest before serving. For the fixed 50% load input, blue returns 110 kW and green returns 112 kW. The script checks the candidate directly and verifies the previous deployment before switching traffic. If the default route fails verification after a switch, it restores and checks the previous deployment. Run one release per endpoint at a time. The endpoint uses `aml_token`. Keep endpoint credentials at the private gateway or authorized client. API Management, WAF, platform egress and online feature stores from the broader reference architecture require their own deployments. [Kubernetes endpoint schema](https://learn.microsoft.com/en-us/azure/machine-learning/reference-yaml-endpoint-online)

## Reproduce the release drill

```sh
python -m pip install jsonschema
kind create cluster --name scoring --kubeconfig ./score.kubeconfig
docker build -t private-scoring:local .
kind load docker-image --name scoring private-scoring:local
python test_scoring.py --image private-scoring:local --kubeconfig ./score.kubeconfig --schemas
python test_router.py --bicep bicep
kind delete cluster --name scoring
```

The test validates the asset files against Microsoft's published Azure ML JSON schemas. Real pods load the generated models through volume mounts. The same scoring request runs through a cluster-internal Service before promotion, after promotion and after rollback. A deliberately mismatched digest fails readiness and leaves blue active. Only a deployed Azure environment can verify the managed inference router's private DNS/TLS, registry authorization, extension health, token audience and scoring capacity under load.
