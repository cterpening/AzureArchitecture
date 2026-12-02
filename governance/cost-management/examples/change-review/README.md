# Review a proposed architecture change

These two synthetic, minimized plans exercise the `review-plan` command in
AzureCostEstScripts. The comparison uses saved per-resource monthly estimates
and runs locally. You can start it before a pricing account or Azure subscription
is available.

Install AzureCostEstScripts from its checkout with `python -m pip install -e .`.
With that environment active, run this from the AzureArchitecture repository root:

```powershell
./scripts/test-plan-cost-review.ps1
```

To inspect a report, run the CLI directly against the saved plan and its matching
estimate file:

```powershell
$sample = 'governance/cost-management/examples/change-review'
$scope = '/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-synthetic'
azure-cost-est review-plan "$sample/terraform.json" --estimates "$sample/terraform-estimates.json" --scope $scope
```

| Case | Evidence and expected review |
|---|---|
| Terraform | A private endpoint modification increases monthly cost by USD 6.50. Deleting the cache disk reduces it by USD 5.00. Review endpoint connectivity and the disk's recovery requirements. The complete estimated monthly delta is USD 1.50. |
| ARM/Bicep what-if | A new disk adds USD 9.75 per month. The subnet modification has no quote. Review affected network clients and request the missing estimate. The known subtotal is USD 9.75 and the total is unknown. |

For another pattern, start with its saved `terraform show -json` or ARM deployment
what-if JSON. Run `review-plan` once to obtain its digest, map estimates by exact
resource address, and supply the intended subscription or resource-group scope.
Keep the saved plan in its authorized boundary as it can contain sensitive values.
Record replacement, continuity, permissions and pricing assumptions in the pattern's
change review. The command performs no deployment.
