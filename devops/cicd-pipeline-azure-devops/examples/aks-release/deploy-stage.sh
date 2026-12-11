#!/usr/bin/env bash
set -euo pipefail
root="$BUILD_SOURCESDIRECTORY/devops/cicd-pipeline-azure-devops/examples/aks-release"
digest=$(cat "$PIPELINE_WORKSPACE/release/digest")
revision=$(cat "$PIPELINE_WORKSPACE/release/revision")
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ && "$revision" == "$BUILD_SOURCEVERSION" ]]
if [[ "$RELEASE_STAGE" == Production ]]; then
  az acr import --name "$TARGET_REGISTRY" --registry "$STAGING_REGISTRY_ID" \
    --source "release-app@$digest" --image "release-app:$BUILD_BUILDID" --force
fi
actual=$(az acr repository show --name "$TARGET_REGISTRY" --image "release-app:$BUILD_BUILDID" --query digest -o tsv)
[[ "$actual" == "$digest" ]]
registry=$(az acr show --name "$TARGET_REGISTRY" --query loginServer -o tsv)
temporary=$(mktemp -d "$AGENT_TEMPDIRECTORY/aks-release.XXXXXX")
kubeconfig="$temporary/config"
trap 'rm -f "$kubeconfig"; rmdir "$temporary"' EXIT
az aks get-credentials --resource-group "$CLUSTER_GROUP" --name "$CLUSTER" --file "$kubeconfig" --overwrite-existing --format exec
kubelogin convert-kubeconfig -l azurecli --kubeconfig "$kubeconfig"
release_args=(--kubeconfig "$kubeconfig" --namespace "$NAMESPACE" --image "$registry/release-app@$digest" --revision "$revision")
case "${DEPLOYMENT_ENGINE:-manifests}" in
  manifests) python3 "$root/release.py" "${release_args[@]}" ;;
  helm) python3 "$root/helm_release.py" deploy --artifacts "$PIPELINE_WORKSPACE/release" "${release_args[@]}" ;;
  *) echo "Unsupported deployment engine" >&2; exit 2 ;;
esac
