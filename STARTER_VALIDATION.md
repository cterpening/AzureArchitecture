# Starter validation checklist

Use [Hub-spoke](networking/hub-spoke-topology/README.md) as the reference for a Terraform and Bicep pair.

- [ ] **Map it.** Record the canonical Microsoft source and stable ID in the catalog. Use separate Terraform and Bicep entry paths and verification statuses. For a genuine gap, mark it planned; do not add empty templates. Call out guidance that is not itself deployable.
- [ ] **Define expected behavior.** List the resources and opt-in/opt-out behaviors that both implementations should share. Explain intentional differences rather than forcing identical resources.
- [ ] **Test Terraform.** From the starter’s `terraform/` directory, initialize with the backend disabled, validate, and run `.tftest.hcl` mock plans. Cover the default and at least one meaningful variation. Routine CI does not apply Terraform or log in to Azure.
- [ ] **Test Bicep.** Compile and check the resulting ARM template. Test meaningful conditions, dependencies, and sample parameters. Record what compile-time checks cannot verify. Routine CI does not deploy the template or use Azure credentials.
- [ ] **Check the docs against both implementations.** Link the real entry files and sample inputs. Explain prerequisites, billable defaults, how to preview changes, cleanup for dedicated test resources, and what the starter does not provision.
- [ ] **Record the evidence.** Distinguish historical testing, current offline checks, and actual sandbox deployments. Record the commands, tool versions, and commit or CI run. Only claim a sandbox deployment when one was performed. Do not publish private code just because it has been tested.

Run both suites before calling a paired starter refreshed. A separately authorized sandbox deploy is useful when service policy, actual routing, quotas, or regional availability matter; follow it with teardown. The [Architecture Center inventory](catalog/architecture-center-coverage.md) and [weekly drift check](catalog/site-coverage.md#private-architecture-center-inventory) track catalog coverage.

## Work one starter at a time

Start with the catalog entry and the actual checked-in entry points. Compare them to the original Microsoft architecture, then write down what the starter does today and which changes this batch will make. An existing implementation or an older test report is evidence of prior work, not a result for the current revision. Keep any unsupported run times, absent capabilities, or untested variants visible; don't silently expand scope to make the two languages look identical.

### Five lanes

| Lane | What it owns | What it hands back |
| --- | --- | --- |
| 1. Architecture and scope | Microsoft source, stable catalog ID, target paths, and a short expected-behavior matrix | What the starter claims, including intentional gaps and differences |
| 2. Terraform | Terraform entry point, inputs, outputs, examples, and provider/runtime compatibility | Small changes plus state or upgrade implications |
| 3. Bicep | Bicep entry point, parameters, modules, and compiled template behavior | Small changes plus API/runtime compatibility and known differences |
| 4. Regression tests | Terraform `.tftest.hcl` mock-plan cases and Bicep compile/structural assertions | Actual results for defaults and at least one meaningful opt-out or variation; where practical, a negative control that proves the assertion can fail |
| 5. Documentation and catalog | Starter README, architecture notes, examples, and applicable catalog status | Real entry links, tested versions, limitations, and commands that match both implementations |

Give each lane a clear file owner. The test lane and implementation lanes should agree on the behavior matrix before working in parallel. Have a separate review pass compare both implementations against that matrix and the docs before integration. Record residual gaps rather than raising the catalog status based on only one language.

### Run in Codex without sharing a checkout

- **Different repositories:** Open each folder in its own VS Code window and start a separate Codex chat in each. Confirm the repository and branch before editing or committing. From a terminal with the VS Code CLI, `code -n <repo-folder>` opens a new window.
- **Same repository, concurrent write sessions:** Use a different Git worktree and branch for each writer, or run the work sequentially. Two VS Code windows opened on the same checkout still share its files. Give one session ownership of integration. Do not have two sessions push to `main` concurrently.
- Tell each session what it owns and which files it must leave alone. Ask it to return the exact entry points, commands, tool versions, results, and anything it couldn't verify. Don't let one finished lane stand in for checks that another lane hasn't run.

### Validate, integrate, and move on

**Log every batch, even when blocked.** Add one dated entry to the [starter
refresh log](STARTER_REFRESH_LOG.md) before handing off. Record the exact files
or scope changed, what was actually run for each language and what passed or
failed, anything merely inspected or carried forward, and whether an Azure
deployment occurred. Include the evidence commit or CI run if available; if
the log ships in the same commit, say so rather than guessing a commit SHA.
Name blockers and the next concrete step. A chat summary is not the work log.


1. Start from current `main`. Keep the review narrow: one starter and its tests/docs. Use [Hub-spoke's workflow](.github/workflows/hub-spoke-validation.yml) as the example for Terraform backend-disabled initialization, validation and mock plans, and for Bicep compile and structural checks. Use the equivalent checked-in commands for the starter you're actually changing.
2. Do not run Terraform apply, deploy Bicep, or change Azure resources as part of routine refresh work. Offline checks do not prove routing, policy, quota, permissions, or live regional availability. Record whether each check ran locally, in CI, or in an authorized sandbox.
3. After independent review and passing relevant checks, integrate the verified batch directly to **`main`**. No PR is required. Re-read the latest head before pushing; resolve conflicts without discarding someone else's changes. Verify the landed commit and check any workflow that actually triggered. If it didn't run, say so rather than claiming CI passed.
4. If a starter is blocked, log its catalog ID, affected language, exact blocker, and the next step in the [backlog](BACKLOG.md). Keep any passing results scoped to what was tested, then move to the next starter. Log missing Architecture Center patterns as planned with a stable ID and verified source; the [coverage table](catalog/architecture-center-coverage.md) tracks those gaps.
5. Treat the public site as a separate publication step. A private mapping or a successful offline test isn't a public release. Review any public copy for credentials, internal references, unsafe defaults, licensing/attribution, and scope. Link the reviewed public code only when it actually exists.
