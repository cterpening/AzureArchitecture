#!/usr/bin/env bash
set -euo pipefail
temporary=$(mktemp -d "$AGENT_TEMPDIRECTORY/scan-release.XXXXXX")
export DOCKER_CONFIG="$temporary/docker"
mkdir -p "$DOCKER_CONFIG" "$BUILD_ARTIFACTSTAGINGDIRECTORY/scan"
trap 'rm -rf -- "$temporary"' EXIT
fetch() {
  curl --proto '=https' --tlsv1.2 --location --fail --silent --show-error "$1" -o "$temporary/tool.tgz"
  printf '%s  %s\n' "$2" "$temporary/tool.tgz" | sha256sum --check --status
  tar -xzf "$temporary/tool.tgz" -C "$temporary" "$3"
}
fetch https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6 trivy
fetch https://github.com/oras-project/oras/releases/download/v1.4.0/oras_1.4.0_linux_amd64.tar.gz d8e1dce2fd8ce996f1d901845b688eb0cf505a6082897606f053825bb47935d1 oras
az acr login -n "$QUARANTINE_NAME"
az acr login -n "$APPROVED_NAME"
az aks get-credentials -g "$CLUSTER_GROUP" -n "$CLUSTER_NAME" --file "$temporary/config" --format exec
kubelogin convert-kubeconfig --kubeconfig "$temporary/config" -l azurecli
python3 "$SOURCE_DIR/scan-promote.py" \
  --trivy "$temporary/trivy" --oras "$temporary/oras" --kubeconfig "$temporary/config" \
  --source "$QUARANTINE_HOST/catalog" --destination "$APPROVED_HOST/catalog" \
  --digest "$(cat "$PIPELINE_WORKSPACE/candidate/digest")" --report "$BUILD_ARTIFACTSTAGINGDIRECTORY/scan/report.json"
