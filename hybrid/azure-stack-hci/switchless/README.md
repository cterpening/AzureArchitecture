# Azure Local switchless storage

The profile supports three or four Azure Local nodes. Every server pair has two direct storage cables and each server has a separate uplink to each of two top-of-rack switches. Network ATC converges management and compute over the uplinks and uses dedicated RDMA adapters for storage. Each storage cable gets a separate IPv4 subnet, with no default gateway on its adapters. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-switchless) · [Three-node dual-link pattern](https://learn.microsoft.com/en-us/azure/azure-local/plan/three-node-switchless-two-switches-two-links) · [Four-node dual-link pattern](https://learn.microsoft.com/en-us/azure/azure-local/plan/four-node-switchless-two-switches-two-links)

| Nodes | Direct cables | Storage ports per node | Management and compute ports per node |
| --- | --- | --- | --- |
| 3 | 6 | 4 | 2 |
| 4 | 12 | 6 | 2 |

## Check the physical installation

Use the OEM's supported machine, adapter, driver, firmware, RDMA technology and cable matrix for the exact Azure Local solution, release, node count and network pattern. Have the installation team record the node, NIC alias, physical slot, port label, subnet and IP address at both ends of each cable. Record both switch chassis and their specific uplink ports. Store the dated OEM release reference with the installation inventory. The checker compares supplied values with that reference manifest. The synthetic fixture has no hardware certification. [Azure Local solutions catalog](https://azurelocalsolutions.azure.microsoft.com/) · [Azure Local physical network requirements](https://learn.microsoft.com/en-us/azure/azure-local/concepts/physical-network-requirements)

1. Generate a working example of the layout, support manifest and inventory with `python tests/fixtures.py 3 example` or use `4`. Replace fixture values with the site's approved BOM, surveyed cabling, exact hardware package, management subnet and Arc machine ARM IDs. Each node uses the same storage and uplink aliases. The two paths between each server pair should be placed on separate cards when the OEM topology supports that layout. Set `separate_cards` in the OEM manifest accordingly.
2. When the storage IPs are commissioned, run `./Collect-Node.ps1 -Layout layout.json -OutputPath node1.json` locally on each node. The script reads actual adapter MAC, model, driver, link speed, RDMA enablement and gateway, then probes the scheduled peer IP from each storage adapter and records the neighbor's MAC. Before commissioning, use the approved installation tool's physical inventory and port traces. Re-run the OS probe once the IPs exist.
3. Export the actual OEM NIC firmware, slot and RDMA technology as a JSON array with `mac`, `firmware`, `card` and, for storage ports, `rdma_mode`. Export direct LLDP adjacency from each switch as a JSON array with `mac`, `switch` and `switch_port`. Use the directly attached host port's advertised MAC. Both exports use actual hardware observations.
4. Join those exports and compile the Azure host network. For four nodes, list all four node files. Wrong cable peers, duplicate MACs, missing uplinks, unapproved firmware, absent RDMA, reused subnets and storage gateways stop the check.

```bash
python inventory.py --nodes node1.json node2.json node3.json --oem-ports oem-ports.json \
  --switch-neighbors lldp.json --output inventory.json
python site_profile.py layout.json inventory.json support.json profile.json
```

## Preview or deploy

Supply the validated `profile.json` and the site's completed `deploymentData` object from its OEM-supported Azure Local deployment template. The site data carries its AD OU/domain, cluster and witness settings, management IP pool, DNS, site-specific configuration and Key Vault secret references. Keep credentials in the referenced vault and review the generated deployment settings. The profile supplies `physicalNodes` and `hostNetwork`, including the two intents, the storage VLAN, explicit per-node address and subnet mask for every adapter, and disabled storage AutoIP. The support manifest can supply approved adapter, QoS and virtual-switch settings in its optional `intent_overrides` object, keyed by `ManagementCompute` or `Storage`. The compiler preserves the selected ports and traffic types. [Deployment settings resource](https://learn.microsoft.com/en-us/azure/templates/microsoft.azurestackhci/2024-04-01/clusters/deploymentsettings)

Both [Terraform](../terraform/switchless.tf) and [Bicep](../bicep/switchless.bicep) use the parent starter's registered cluster. An omitted `switchless` input preserves the baseline. For an existing cluster import it into the appropriate Terraform state or use the existing Bicep deployment ownership. Use the correct cluster name and resource group. The ARM child resource is named `default`.

```bash
# From this directory, generate Terraform's JSON variable file from the two real inputs.
python -c "import json,pathlib; p=pathlib.Path; load=lambda f:json.loads(p(f).read_text(encoding='utf-8-sig')); p('site.tfvars.json').write_text(json.dumps({'switchless':{'profile':load('profile.json'),'siteData':load('deploymentData.json'),'mode':'Validate'}}))"
terraform -chdir=../terraform plan -var-file=../switchless/site.tfvars.json -var=project_name=site
```

For Bicep, add the following input to a copy of the site's existing parameter file, with the paths relative to that file. A preview displays the ARM change. Applying mode `Validate` submits the provider's validation workflow against the Arc machines. Retain its result and the OEM site review, then select `Deploy` in the authorized commissioning window.

```bicep
param switchless = {
  mode: 'Validate'
  profile: loadJsonContent('./profile.json')
  siteData: loadJsonContent('./deploymentData.json')
}
```

## Observe a physical link failure

During an authorized maintenance drill, use a dedicated writable SMB share on the chosen peer node. Start the watcher on the source node with both scheduled paths up. The rehearsal must have a working cluster witness, healthy volumes, spare bandwidth and the availability headroom for the chosen topology. Verify SMB Direct and the expected client/server adapter IPs with `Get-SmbMultichannelConnection` before touching a cable.

```powershell
./Watch-StoragePath.ps1 -AdapterToDisconnect Storage1 -SurvivingAdapter Storage2 `
  -SurvivingPeerIp 10.9.2.3 -WitnessDirectory '\\node2\drill' -TimeoutSeconds 120
```

The technician disconnects and reconnects the named direct cable. The watcher writes and flushes a fresh SMB receipt, reads it back, and checks the surviving RDMA-capable SMB path while the first adapter is down. Record the returned write count, writes while down and maximum observed gap. Verify cluster volumes, repair status, RDMA counters, throughput and both links after recovery. Separately exercise each ToR uplink under the site's switch failover procedure. In a switchless installation the reference pattern fixes the machine count. Moving to additional nodes requires a supported target topology and the vendor's expansion procedure. [Network design and failure testing](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-local-switchless)

## Local evidence

```bash
python tests/test_site.py
terraform -chdir=../terraform init -backend=false
terraform -chdir=../terraform test
python tests/test_bicep.py --bicep bicep
python tests/network_drill.py
```

The last command creates and cleans up isolated Docker Ethernet networks, with two synthetic ToRs and one network per direct cable. It writes or reads a payload through each of six three-node and twelve four-node paths, disconnects a storage port and one entire uplink network, and proves the same SHA-256 receipt remains accessible through the surviving cable and uplink. Reattachment restores the original paths. Terraform mock plans and Bicep snapshots exercise default, three-node validation, four-node deployment and invalid inputs. Certified hardware, Network ATC, S2D, RDMA and physical switch behavior require a site drill.
