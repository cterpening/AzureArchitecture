# Starter validation checklist

Use [Hub-spoke](networking/hub-spoke-topology/README.md) as the reference for a Terraform and Bicep pair.

- [ ] **Map it.** Record the canonical Microsoft source and stable ID in the catalog. Use separate Terraform and Bicep entry paths and verification statuses. For a genuine gap, mark it planned; do not add empty templates. Call out guidance that is not itself deployable.
- [ ] **Define expected behavior.** List the resources and opt-in/opt-out behaviors that both implementations should share. Explain intentional differences rather than forcing identical resources.
- [ ] **Test Terraform.** Initialize with the backend disabled, validate, and run `.tftest.hcl` mock plans. Cover the default and at least one meaningful variation. Routine CI does not apply Terraform or log in to Azure.
- [ ] **Test Bicep.** Compile and check the resulting ARM template. Test meaningful conditions, dependencies, and sample parameters. Record what compile-time checks cannot verify. Routine CI does not deploy the template or use Azure credentials.
- [ ] **Check the docs against both implementations.** Link the real entry files and sample inputs. Explain prerequisites, billable defaults, how to preview changes, cleanup for dedicated test resources, and what the starter does not provision.
- [ ] **Record the evidence.** Distinguish historical testing, current offline checks, and actual sandbox deployments. Record the commands, tool versions, and commit or CI run. Only claim a sandbox deployment when one was performed. Do not publish private code just because it has been tested.

Run both suites before calling a paired starter refreshed. A separately authorized sandbox deploy is useful when service policy, actual routing, quotas, or regional availability matter; follow it with teardown. The full catalog drift check is tracked separately in [the backlog](BACKLOG.md#later-reconcile-the-full-architecture-center-catalog).
