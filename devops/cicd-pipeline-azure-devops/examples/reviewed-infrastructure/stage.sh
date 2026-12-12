#!/usr/bin/env bash
set -euo pipefail
root="$BUILD_SOURCESDIRECTORY/devops/cicd-pipeline-azure-devops/examples/reviewed-infrastructure"
scope="/subscriptions/$TARGET_SUBSCRIPTION/resourceGroups/$TARGET_GROUP"
build="$SYSTEM_COLLECTIONID/$SYSTEM_TEAMPROJECTID/$SYSTEM_DEFINITIONID/$BUILD_BUILDID"
temporary=$(mktemp -d "$AGENT_TEMPDIRECTORY/reviewed-infra.XXXXXX")
trap 'rm -rf -- "$temporary"' EXIT
bundle="$PIPELINE_WORKSPACE/incoming-$TARGET_ENV"
if [[ "$ACTION" == prepare ]]; then
  bundle="$BUILD_ARTIFACTSTAGINGDIRECTORY/candidate"
elif [[ "$ACTION" == sign ]]; then
  # A fresh copy keeps the unsigned review artifact available for later comparison.
  cp -r "$bundle" "$BUILD_ARTIFACTSTAGINGDIRECTORY/signed"
  bundle="$BUILD_ARTIFACTSTAGINGDIRECTORY/signed"
fi
mkdir -p "$bundle"
expected=(--engine "$ENGINE" --bundle "$bundle" --root "$root/terraform" --policy "$root/policy.json"
          --revision "$BUILD_SOURCEVERSION" --build "$build" --environment "$TARGET_ENV" --scope "$scope")
if [[ "$ENGINE" == terraform ]]; then
  [[ "$(terraform version -json | jq -r .terraform_version)" == 1.13.5 ]]
  tf=(terraform "-chdir=$root/terraform")
  if [[ "$ACTION" == sign ]]; then
    "${tf[@]}" init -backend=false -input=false -lockfile=readonly
  else
    current=$(az account show --query id -o tsv)
    [[ "${current,,}" == "${TARGET_SUBSCRIPTION,,}" ]]
    export ARM_USE_OIDC=true ARM_USE_AZUREAD=true ARM_SUBSCRIPTION_ID="$TARGET_SUBSCRIPTION"
    export ARM_CLIENT_ID="$servicePrincipalId" ARM_TENANT_ID="$tenantId" ARM_OIDC_TOKEN="$idToken"
    "${tf[@]}" init -input=false -lockfile=readonly -backend-config="storage_account_name=$STATE_ACCOUNT" \
      -backend-config="container_name=$STATE_CONTAINER" -backend-config="key=reviewed/$TARGET_ENV.tfstate"
    if [[ "$ACTION" == prepare ]]; then
      export TF_VAR_resource_group_name="$TARGET_GROUP" TF_VAR_location="$TARGET_LOCATION"
      export TF_VAR_storage_name="$TARGET_STORAGE" TF_VAR_workspace_id="$TARGET_WORKSPACE"
      TF_VAR_tags=$(jq -cn --arg env "$TARGET_ENV" '{Environment:$env}')
      export TF_VAR_tags
      "${tf[@]}" plan -input=false -out="$bundle/plan.tfplan"
    fi
  fi
elif [[ "$ENGINE" == arm && "$ACTION" == prepare ]]; then
  [[ "$(bicep --version)" == *"0.49.2"* ]]
  bicep build "$root/bicep/main.bicep" --outfile "$bundle/template.json"
  jq -n --arg s "$TARGET_STORAGE" --arg w "$TARGET_WORKSPACE" --arg l "$TARGET_LOCATION" --arg e "$TARGET_ENV" \
    '{"$schema":"https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#","contentVersion":"1.0.0.0","parameters":{"storageName":{"value":$s},"workspaceId":{"value":$w},"location":{"value":$l},"tags":{"value":{"Environment":$e}}}}' > "$bundle/parameters.json"
  az deployment group what-if --subscription "$TARGET_SUBSCRIPTION" --resource-group "$TARGET_GROUP" --mode Incremental \
    --template-file "$bundle/template.json" --parameters "@$bundle/parameters.json" --result-format FullResourcePayloads \
    --no-pretty-print --output json > "$bundle/what-if.json"
fi
case "$ACTION" in
  prepare) python3 "$root/review.py" prepare "${expected[@]}" ;;
  sign) python3 "$root/review.py" sign "${expected[@]}" --key-id "$SIGNING_KEY_ID" ;;
  apply)
    az keyvault key download --id "$SIGNING_KEY_ID" --file "$temporary/review.pem" --encoding PEM
    python3 "$root/review.py" apply "${expected[@]}" --public-key "$temporary/review.pem"
    ;;
  *) exit 2 ;;
esac
