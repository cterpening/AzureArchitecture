# CLAUDE.md — Project Instructions for Claude Code

<!-- Drop this file in the root of any repository to guide Claude Code behavior. -->

## Core Behavior

- When requirements are ambiguous, **ask a clarifying question** before proceeding.
- Do not silently stop or pause — explain what you need to continue.
- Prefer small, incremental changes over large rewrites.
- Keep existing code style, formatting, and conventions.

## Safety Defaults

- Never commit, push, or expose secrets, API keys, or tokens.
- Mask sensitive values in output with placeholders (e.g., `****`).
- Do not run destructive commands (`rm -rf`, `git reset --hard`, `DROP TABLE`) without explicit confirmation.
- Treat `.env`, credentials files, and private configs as sensitive — never print contents.

## File Editing

- Read files before modifying them.
- When editing, preserve surrounding context and formatting.
- Do not add docstrings, comments, or type annotations to code you did not change.
- Do not refactor or "improve" code beyond what was requested.

## Testing

- Run existing tests after making changes if a test suite is available.
- Do not skip or delete failing tests — fix them or flag them.

## Documentation

- Update relevant docs when behavior changes (README, setup guides, changelogs).
- Keep inline comments accurate — if you change behavior, update the comment.

## Git Workflow

- Commit messages should be concise and descriptive.
- Do not force-push or rewrite published history.
- Do not push to the default branch directly — prefer feature branches.

## Custom Rules

<!-- Add project-specific rules below this line. -->

- Before marking any pattern as `implemented` in `IMPLEMENTATION_LOG.md` or closing a related issue, run `/validate-pattern` to confirm `terraform fmt`, `terraform validate`, and `az bicep build` all pass and that no `.terraform/`, `*.tfstate`, or compiled `bicep/main.json` artifacts remain.

# Azure Projects
- Prefer Azure CLI commands with explicit scope and predictable output such as `--output table` or `--output json` over portal-only steps.
- Prefer Bicep or ARM/Bicep-first workflows for infrastructure changes; treat portal edits as diagnostics or last-resort recovery.
- Make Azure choices that align with Cloud Adoption Framework habits by default: consistent naming, standard tags, least-privilege RBAC, managed identity, and environment-aware resource grouping.
- Prefer managed identity for Azure-hosted workloads and Key Vault for secrets; do not introduce shared keys or connection strings unless the workload genuinely requires them.
- Include standard tags such as environment, application, owner, cost center, and data classification when a resource template or deployment change is introduced.
- Never print or commit subscription IDs, tenant IDs, object IDs, access tokens, or `*.publishsettings` contents unless the user explicitly asks for those identifiers.
- When proposing names, prefer short, consistent patterns that can map cleanly to CAF-style workload, environment, region, and instance tokens.
- Run `az deployment group what-if`, `az deployment sub what-if`, or the matching scope before a material infrastructure deployment when the environment supports it.

# Terraform Projects
- Always run `terraform fmt` on changed Terraform files and prefer `terraform validate` before proposing a plan or apply step.
- Prefer modules over repeated resource blocks once a pattern appears more than once or needs independent testing.
- Never commit `*.tfstate`, `*.tfstate.backup`, generated plan binaries, or secrets-bearing `*.tfvars` files.
- Prefer `for_each` over `count` when resource identity matters or future refactors are likely.
- Pin provider versions intentionally and call out upgrade impact before changing them.
- Treat `terraform plan` as the minimum review artifact before any apply-oriented workflow.
- Avoid `terraform apply -auto-approve` and `terraform destroy` unless the user explicitly approves a destructive workflow.
- When the target platform is Azure, prefer azurerm and azapi patterns that keep naming, tagging, and identity choices consistent with the surrounding platform guidance.

# Bicep Projects
- Prefer Bicep modules over large monolithic templates once a deployment has clear reusable boundaries.
- Keep parameters explicit and typed; use secure parameters or Key Vault references for secrets.
- Use clear `targetScope` values and avoid mixing scopes casually within a single file.
- Prefer `existing` references and module outputs over duplicated resource declarations.
- Run `bicep build` and the appropriate `az deployment * what-if` command before a material deployment change.
- Add diagnostic settings, private endpoints, and identity choices deliberately when the resource type supports them.

# GitHub Actions Projects
- Prefer reusable workflows and small, composable jobs over one large workflow file.
- Pin third-party actions to trusted versions or SHAs where the repo's policy expects it.
- Keep workflow `permissions` explicit and least-privilege.
- Prefer OIDC federation over long-lived cloud secrets when a cloud provider supports it.
- Be deliberate with cache keys and avoid stale or overly broad caches.

# Kubernetes Projects
- Treat this preset as AKS-aware Kubernetes guidance: use the general Kubernetes rules everywhere, and apply AKS-specific identity, networking, and deployment checks only when the target cluster is AKS.
- Prefer workload identity over long-lived secrets when the platform supports it.
- Keep pod security, RBAC, ingress exposure, and namespace scope explicit.
- Require liveness and readiness probes plus CPU and memory requests and limits for production workloads.
- Prefer Helm values hygiene and small manifest changes over large opaque diffs.

## Git & GitHub Workflows
### Commit Messages
- Follow conventional commits: `type(scope): description` (e.g., `feat(auth): add login flow`).
- Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `chore`.
- Keep descriptions under 72 characters; use present tense ("add feature" not "added feature").
- If a commit references an issue or PR, add it in the footer: `Fixes #123` or `Relates-To: #456`.
- Avoid imperative mood for commit messages that describe fixes or refactorings; use "Fix X bug" or "Refactor Y module".
### PR Messages
- Write PR titles in the same conventional commit style: `type(scope): short description`.
- Include a clear summary of what changed and why (motivation, problem statement, solution).
- List breaking changes explicitly at the top of the PR description if any exist.
- Reference related issues: `Fixes #123`, `Closes #456`, `Relates-To: #789`.
- If the PR is a work-in-progress, prefix the title with `[WIP]` or `[DRAFT]` and mark as draft on GitHub.
- Include test coverage notes: "Added X unit tests" or "Verified manually on Y scenario".
### Local Git Workflows
- Keep feature branches short-lived; rebase often and merge when ready (`git rebase main` before pushing).
- Use `git status` and `git diff` to review changes before staging (`git add`).
- Run `git diff --staged` to review staged changes before committing.
- Use `git commit --amend` (without `--force-with-lease`) only if the commit has not been pushed.
- If a commit must be amended after push, use force-with-lease: `git push --force-with-lease` (safer than `--force`).
- Create descriptive branch names: `feature/user-auth`, `fix/login-timeout`, `docs/api-readme` (avoid vague names like `update` or `fix-stuff`).
### Code Review Hygiene
- Before requesting review, run the repo's full test suite locally (`npm test`, `pytest`, `dotnet test`, etc.).
- Ensure all lint checks pass (`eslint`, `ruff`, `PSScriptAnalyzer`, etc.) before pushing.
- Squash trivial commits (e.g., "Fix typo") into the main commit before merging if the repo prefers clean history.
- Respond to all review comments; if you disagree, explain your reasoning clearly.
- Push updates to the branch; do not force-push unless coordinating with the reviewer.
### Common Safety Guards
- Never commit secrets, API keys, `.env`, or private configuration files.
- Use `.gitignore` patterns consistently; if you need local files ignored, add them to `.gitignore` or `.git/info/exclude`.
- Always verify `git diff` output before committing, especially when using `--all` or `-A` flags.
- If a destructive command is needed (`reset --hard`, `rebase --interactive`), create a backup branch first.
- Use `git reflog` to recover accidentally deleted commits or branches within a few days.
### Rebase & Merge Strategy
- Prefer `git rebase` on feature branches to keep history linear; use `git merge --no-ff` when integrating to main only if the repo prefers explicit merge commits.
- Use interactive rebase (`git rebase -i`) to clean up commits, but only on local branches not yet pushed.
- If rebasing a shared branch, coordinate with teammates and use `git push --force-with-lease`.
- After merging a feature branch, delete it locally and remotely: `git branch -d <branch>` and `git push origin --delete <branch>`.
