# Azure IaC diagram evaluation baseline

This baseline defines what the architecture-views source adapter must
extract from three network examples, what it must leave unresolved, and which source
problems it must report. The first delivery is an overview and engineering network
view with linked firewall, NSG and route tables in HTML/SVG and editable Draw.io.

The expected facts are pinned to source commit
`9338f97fc2501a048a42cedaa063840f7ab07cb5`. Inputs are the complete top-level Terraform
module files in each selected example. No input overrides are supplied. Defaults are
documented as defaults; they are not assertions about deployment inputs or instances.

## Delivered packages and results

Runtime/skill **2.3.0** generates the three icon-bearing v2 packages below. Each has an overview,
network/control view, expandable configuration/rule/route tables, original Architecture
Center link, source hashes, coverage ledger, saved composition and replay inputs.

| Case | HTML / SVG portfolio | Editable Draw.io |
|---|---|---|
| Zero-trust firewall | [Open portfolio](../../../diagrams/architecture/zero-trust-firewall/v2/index.html) | [Two sheets](../../../diagrams/architecture/zero-trust-firewall/v2/architecture.drawio) |
| Hub-spoke | [Open portfolio](../../../diagrams/architecture/hub-spoke/v2/index.html) | [Two sheets](../../../diagrams/architecture/hub-spoke/v2/architecture.drawio) |
| Secure hybrid | [Open portfolio](../../../diagrams/architecture/secure-hybrid/v2/index.html) | [Two sheets](../../../diagrams/architecture/secure-hybrid/v2/architecture.drawio) |

The [runtime evaluation](runtime-validation-v2.json) passes **311 assertions** against
the independently authored expectations: all 61 selected declarations, expected typed
relationships, 12 NSG rules, 10 firewall rules, 6 routes, configuration facts and defaults.
All 40 original source fingerprints still match. Byte-identical replay passes for all
three packages. Two held-back cases, firewall-premium and vpn-gateway, add coverage and
replay checks; VPN gateway itself is explicitly outside the current mapping profile.

**All three packages are diagnostic drafts.** Full syntax/reference inspection found
additional source errors beyond the initial review. Zero-trust uses undeclared
`local.environment` and repeats `count` in `monitoring.tf:88-89`. Secure-hybrid repeats
`count` in eight monitoring resources as well as its previously known undefined variable.
Hub-spoke retains its duplicate addresses and undeclared references. These findings
supersede the original zero-trust clean-source disposition; the original topology/rule
expectation file is preserved unchanged. No IaC was repaired to make the evaluation pass.

The [visual review](review-v2/visual-review.json) records browser navigation, source links,
package hashes, SVG inspection and captures. The selected Azure SVG icons are embedded
in both views and Draw.io, with hashes and relative library paths in each package's
`icon-manifest.json`. Replay uses the bundled assets without the original library folder.
The [reviewed icon map](../../../diagrams/architecture/inputs/azure-network-icons.json)
records the user-approved Firewall Policy icon reuse with the explicit **Policy rule
group** label. Missing assets or mappings require a question before generation.
These remain engineering baselines; customer composition acceptance remains with the user.
Draw.io XML, graph records and geometry are checked; desktop Draw.io editing was not
exercised. No provider validation, engine execution or Azure collection was performed.

Repeat the semantic evaluation using `evaluate-runtime.py` with explicit
`--toolkit-root`, `--target-root`, `--icon-root` and target-relative `--icon-map`;
omit `--out` to print, or supply a new target-owned
receipt path. Follow the portable skill's Azure IaC guide for new-version generation
and replay. Keep pinned parser prerequisites and the recorded runtime/profile hashes.

## Evaluation files

| File | Purpose |
|---|---|
| [expected-results.json](expected-results.json) | Manually source-reviewed expectations, article references, forbidden claims, ten mutation scenarios and later coverage gaps |
| [source-snapshot.json](source-snapshot.json) | SHA-256 fingerprints for 40 files and the full 106-declaration resource ledger, including declarations outside the first network scope |
| [validation.json](validation.json) | Checks of source ranges, declaration anchors, selected values and known defects; separate status for unexecuted runtime checks |
| [evaluate-runtime.py](evaluate-runtime.py) | Repeatable comparison against the original expected facts, source snapshot and held-back cases |
| [runtime-validation-v2.json](runtime-validation-v2.json) | Current semantic/coverage/replay checks and additional source diagnostics |
| [review-v2/visual-review.json](review-v2/visual-review.json) | Current icon-bearing SVG review, local HTML navigation, package hashes, screenshots and remaining review limits |
| [runtime-validation.json](runtime-validation.json), [review/visual-review.json](review/visual-review.json) | Historical 2.2.0 / v1 receipts; original v1 packages are preserved |

Expectations were authored from direct source inspection independently of the
proposed extractor. They are not generated output from that extractor and have not
received a second-person review. The one-off source checks are narrower than a full
HCL parser or Terraform validation. Source hashes use working-tree bytes, so even a
line-ending conversion requires rechecking the snapshot.

## Three reference cases

Counts below describe resource declarations and inline rules/routes, not deployed
instances. Conditional resources remain conditional. Shared route tables are counted
once even when associated with more than one subnet.

| Case | Selected network declarations | Custom NSG rules | Firewall rules | Routes | Expected treatment |
|---|---:|---:|---:|---:|---|
| Zero-trust firewall | 20 | 4 | 4 | 1 | Diagnostic draft: undeclared local and duplicate count found by the parser |
| Hub-spoke topology | 18 | 0 | 0 | 1 | Duplicate declarations prevent accepted publication; retain diagnostics and symbolic network observations |
| Secure hybrid network | 23 | 8 | 6 | 4 | Partial network observations with undeclared-input diagnostic and an explicitly unattached firewall policy |

The selected declarations cover resource groups, VNets/subnets, public IPs, firewall
and policy structures, NSGs, route tables, subnet associations and peerings. The
remaining declarations are accounted for in the ledger rather than silently omitted.

### Zero trust firewall

The [source module](../../../../security/zero-trust-network-firewall/README.md)
declares a VNet, five subnet declarations, two NSGs, one route table shared by the
workload and management subnets, and a firewall with an explicit policy attachment.
The default route references the firewall's computed private IP; its literal value
is unknown in this evidence. Bastion, intrusion detection and TLS configuration
retain their source conditions.

The [Terraform policy](../../../../security/zero-trust-network-firewall/terraform/firewall.tf#L63)
contains four collections with one rule each: Windows Update, Azure Monitor, DNS
and NTP. The [Bicep counterpart](../../../../security/zero-trust-network-firewall/bicep/main.bicep#L423)
contains only Windows Update and DNS. Its Windows Update list has five FQDN entries,
versus nine in Terraform. These are later Bicep-comparison expectations, not an
assumption that the two implementations are equivalent.

The [original Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)
includes Application Gateway ahead of Firewall and a web workload. This Terraform
module has no Application Gateway or VM workload declarations. The source-derived
diagram should preserve that difference and link to the reference for context.

### Hub spoke topology

The [source module](../../../../networking/hub-spoke-topology/README.md) expresses
spokes through `for_each` and a local map. The variable default contains two spoke
objects; the first source-only increment records the defaults and symbolic repeated
declarations rather than claiming two planned or deployed instances. NSG blocks
have no custom rule declarations. Azure platform defaults must not be invented as
source facts.

Whole-module diagnostics are essential:

- `azurerm_log_analytics_workspace.main` appears in both
  [main.tf](../../../../networking/hub-spoke-topology/terraform/main.tf#L34) and
  [monitoring.tf](../../../../networking/hub-spoke-topology/terraform/monitoring.tf#L6).
- `azurerm_monitor_diagnostic_setting.main` also appears in both files.
- References to `azurerm_resource_group.main`, `azurerm_firewall.main`,
  `var.environment` and `local.tags` lack matching declarations. The actual resource
  group and firewall addresses end in `.network` and `.hub`, respectively.

The adapter must report both duplicate locations and cannot drop monitoring files
to turn this into a valid whole-module input. The
[Microsoft hub-spoke reference](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke)
supplies design context; it cannot resolve source conflicts. A separate neutral
synthetic fixture should test successful repeated-declaration handling.

### Secure hybrid network

The [source module](../../../../networking/secure-hybrid-network/README.md) declares
one VNet, five subnet declarations, two NSGs, two route tables, one firewall and one
policy. Its main policy group has three collections and six rules. The second group,
named `firewall_association`, contains zero collections and has `depends_on` entries.

The [firewall block](../../../../networking/secure-hybrid-network/terraform/firewall.tf#L12)
has no `firewall_policy_id`. The
[association comment and ordering dependencies](../../../../networking/secure-hybrid-network/terraform/firewall.tf#L147)
therefore must not create a policy-attachment edge. The policy and its declared rules
can be shown separately, marked as having no source-declared firewall attachment.

The internal route table's on-premises route selects only
`var.on_premises_address_space[0]`; it does not represent every possible list member.
Both tables use `disable_bgp_route_propagation = false`; preserve the actual property
and value, including its inverse wording compared with other examples.

There is also a source diagnostic: [locals.tf](../../../../networking/secure-hybrid-network/terraform/locals.tf#L2)
references undeclared `var.log_retention_days`; the declared input is
`log_analytics_retention_days`. This baseline does not repair it. Required VPN inputs
remain unspecified, and the sensitive shared key must never appear in a diagram.

The [Microsoft secure hybrid reference](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz)
describes a hub/spoke design with a VM scale set and load balancer. Those resource
declarations are absent here. Keep the source's single-VNet topology visible rather
than copying the reference drawing. Reference pages were reviewed on 2026-10-24.

## First visual acceptance

Use the zero-trust case for the first preview. Show a bounded network overview and a
second view emphasizing subnet placement and typed associations. Put rule details
and long expressions in linked tables, with a short unknown/conditional indicator
on the relevant diagram object. Provide a legend, source links and the original
article link. Policy hierarchy and shared associations must remain understandable
without following every connector across the overview.

HTML/SVG and Draw.io must represent the same selected facts and saved composition.
Automatic drafts and curated layouts are both required. Curated positions belong
to target-owned presentation data keyed by stable IDs; importing arbitrary Draw.io
edits back into that data is later work. Use neutral shapes for dependency-free tests
and explicitly supplied local Azure icons for branded presentation checks.

## Test sequence

1. Verify source fingerprints before using this baseline. Compare all selected files
   and their declaration ledger; a changed file requires reviewing affected expected
   facts, not merely replacing the stored hash.
2. Implement syntax/file-selection checks and diagnostics first. Preserve duplicate
   addresses and source ranges; do not use resource-header regex scanning as the
   production HCL reader.
3. Compare extracted facts against the independent expectations. Every selected
   supported fact must match; every unsupported declaration must remain accounted for.
   A successful error diagnostic is a passing negative test, not a valid architecture.
4. Run the ten mutations in disposable test copies. Preserve this source snapshot.
   Verify stale-source detection, semantic changes, identity stability and saved layout.
5. Check HTML links/table navigation, SVG readability, Draw.io XML and editable
   objects, and agreement between formats. Replay with fixed inputs and logical time.
6. Evaluate additional catalog examples not used to develop these mappings. Report
   accuracy, unsupported coverage, reference alignment, visual acceptance and replay
   separately; successful file generation alone is insufficient.

## Remaining fixture coverage

The catalog provides realistic network and service examples. Dedicated fixtures
still need to cover OpenTofu file precedence, JSON variants, malformed syntax,
missing/remote modules, unsupported override semantics, secret redaction and
script-like labels. NAT, standalone routes/NSG rules, ASG/IP groups and inherited
policies need their own expectations as those mappings enter scope. Provider and
engine versions must be recorded when actual compatibility checks run.

The original `validation.json` confirms source expectations only. Completed runtime
checks and generated portfolios are recorded separately above. Azure observations,
effective routes/access and traffic remain separate later evidence.
