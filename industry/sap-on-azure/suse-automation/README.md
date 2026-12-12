# Automate a SUSE SAP landscape on Azure

Use this pilot with the SAP starter's [Terraform](../terraform/) or [Bicep](../bicep/) deployment. Both create SLES for SAP HANA, central-services and application VMs, private networking and optional HA load balancers. The pilot reads the running Azure resources, verifies installation media on a read-only Azure Files share and runs Salt locally on individually selected guests. The state bundle contains pinned upstream SUSE HANA, NetWeaver and HA formulas and their Salt extensions. [Microsoft architecture](https://learn.microsoft.com/azure/architecture/solution-ideas/articles/sap-workload-automation-suse) · [SUSE automation guide](https://documentation.suse.com/sles-sap/15-SP7/single-html/SLES-SAP-guide/)

## Prepare the hosts and media

1. Select approved supported SLES for SAP and SAP application releases, region, certified sizes and availability design. Check the starter's marketplace image against your team's current certification and SUSE life-cycle requirements. Use the parent [landscape](../landscape/) profile for native short hostnames or preconfigure valid SAP hostnames during deployment. The inventory expects a HANA primary, ASCS and primary application server. HA adds a HANA secondary and ERS, with additional application servers optional. Bring up the Azure hosts through your usual Terraform apply or Bicep deployment.
2. In an approved private Azure Files SMB share, have the SAP media curator publish the selected licensed media and convey the trusted SHA-256 manifest independently of the share. Mount the share read-only on each guest with its supported identity, private DNS and Kerberos configuration. Use `//<account>.file.core.windows.net/<share>` on Linux, with a dedicated mount such as `/sapmedia`. Set directory/file ACLs and network access for the readers. Where the role is absent, the stand-alone [Terraform](terraform/media.tf) and [Bicep](bicep/media.bicep) overlays grant **Storage File Data SMB Share Reader** to an existing group at exactly that existing share. Deploy Bicep to the media account's resource group or pass its share ARM ID to Terraform. The storage owner controls media publication, domain integration, private endpoints and ACLs. [Azure Files authorization](https://learn.microsoft.com/azure/storage/files/storage-files-identity-assign-share-level-permissions)
3. Copy [profile.example.json](profile.example.json). Set actual resource group, subscription, region, SID, guest roles, two-digit instance numbers, approved SUSE SAP marketplace image and media manifest. The example filenames and digest placeholders require substitution. Install Python 3.10+, Git and authenticated Azure CLI on the control machine. Run `python inventory.py profile.json approved-inventory.json` with read access to the selected Azure VMs and NICs. The tool reads only the named VMs/primary NICs, checks mutual ARM references, SUSE SAP image, private IPs and topology, and emits host-specific data. For an offline review provide matching `az vm show` and `az network nic show` objects as a JSON array of `{"vm":...,"nic":...}` with `--exports`.
4. Clone the four public SUSE repositories named in [formulas.lock.json](formulas.lock.json) under a local `repos/` directory. For example, the repository named `saphanabootstrap-formula` comes from `https://github.com/SUSE/saphanabootstrap-formula.git`. Run `python bundle.py approved-inventory.json repos generation`. It exports only tracked content at the four recorded commits, stages the operator state and returns a SHA-256 covering every bundle file. Distribute the generation read-only and convey that digest to the guest operator through the approved release channel. Keep a root-owned copy of this starter's Python scripts together on the guest. [SUSE HANA formula](https://github.com/SUSE/saphanabootstrap-formula) · [SUSE NetWeaver formula](https://github.com/SUSE/sapnwbootstrap-formula) · [SUSE HA formula](https://github.com/SUSE/habootstrap-formula) · [SUSE Salt extensions](https://github.com/SUSE/salt-shaptools)

## Converge the guest

Install supported Salt, SUSE's saptune and the guest packages and Salt-interpreter dependencies required by the pinned formulas. Verify vendor support for the selected revisions and releases. As the guest administrator, run the following after Azure provisioning finishes. Suitable deployment automation invokes the same commands locally for each allowed host, so credentials and installers stay out of Terraform state and ARM deployment outputs.

```bash
python guest.py prepare generation /sapmedia --expected-bundle "$APPROVED_BUNDLE"
python guest.py review generation /sapmedia --expected-bundle "$APPROVED_BUNDLE"
# For ASCS, ERS, PAS and AAS, lay out the selected instance's guest directory.
python guest.py layout generation /sapmedia --expected-bundle "$APPROVED_BUNDLE"
```

The runner verifies the actual SLES SAP base product, VM resource ID through Azure IMDS, local hostname, exact read-only CIFS mount and every approved media checksum. Preparation writes the local host inventory and media manifest. Review compiles the matching vendor tuning solution. Layout runs SUSE's NetWeaver instance-directory state. Repeat preparation and layout after configuration changes to observe convergence. The production gate requires the independently conveyed bundle digest.

## Install and operate in an entitled landscape

Use a protected root-owned mode 0600 JSON pillar per host based on SUSE's pinned `pillar.example` for [HANA](https://github.com/SUSE/saphanabootstrap-formula/blob/49309439a5427550f3483c39d5ad1bd61acf7b40/pillar.example), [NetWeaver](https://github.com/SUSE/sapnwbootstrap-formula/blob/5ed78f4537516c91641cea0096e09461b2921d1c/pillar.example) and, for each HA pair, [Pacemaker](https://github.com/SUSE/habootstrap-formula/blob/50edfd7267d93f887276c9213c6f2158b2015472/pillar.example). Supply credentials through your protected configuration system. Preserve the release's vendor field names and review its commands, filesystem and shared-disk behavior before use.

- For HANA, supply its selected installation media, node-specific installation and exporter settings. HA requires primary/secondary replication, backup, user store, SAPHanaSR hooks, fencing and independent load-balancer health checks.
- For NetWeaver, match the selected ASCS, ERS, PAS or AAS role and instance. Include the required database installation on the designated host, virtual hosts, SAP executable directory, SWPM archive, SAPCAR and additional media required by your product. Give the SAP SID its dedicated `/var/tmp/sap-pilot-<lowercase-sid>/swpm` work folder and use `clean_nfs: false`. Declare the hashes of every file in any extracted media directory referenced by the pillar. Use a separate writable guest location for extraction, working data and installation output.
- Set `monitoring_enabled` on the application formulas, configure the HANA exporter's read-only database account and connect the deployed exporters to your private Prometheus/Grafana service. For HA use the correct create/join and fencing configuration for each selected two-node pair. Keep the normal maintenance, backup and rollback process in place.

```bash
python guest.py install generation /sapmedia --expected-bundle "$APPROVED_BUNDLE" --vendor-pillar /run/approved/vendor.json
# HA only, per the site's installation sequence and separately approved fencing plan
python guest.py cluster generation /sapmedia --expected-bundle "$APPROVED_BUNDLE" --vendor-pillar /run/approved/vendor.json
```

Coordinate HANA database creation and replication, ASCS/ERS, then PAS/AAS according to the installed SAP release. A return receipt counts Salt states and changes without exposing private pillar values. Some upstream commands, including starting saptune, may report work on repeated full product runs. For live acceptance, retain the authorized SLES registration, vendor-supported versions, signed media/approved fingerprints, successful install receipts, HANA `HDB info` and replication status, SAPControl `GetProcessList`, Pacemaker quorum/fencing and failover results, and a real exporter scrape. The local trial covers open-source guest configuration. Product installation, HA takeover and monitoring with live SAP data need licensed hosts.

## Repeat the local tests

Download the official [Salt 3008.6 Linux x86-64 onedir release](https://github.com/saltstack/salt/releases/tag/v3008.6) to a temporary Docker build context as `salt.tar.xz`. The Dockerfile verifies the pinned digest before extraction. From this folder run:

```bash
docker build -f tests/Dockerfile -t local-sap-salt-pilot:3008.6 /path/to/build-context
python tests/convergence.py /path/to/repos
python tests/access.py
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
```

The convergence test uses three separate real Salt guests on an isolated network, synthetic read-only media and Azure API fixtures. It applies the host state twice, breaks its managed file and verifies repair. On ASCS/PAS it repeats this exercise against the pinned SUSE instance-directory formula. It also compiles both vendor tuning formulas, validates a five-host HA inventory and rejects mismatched resources, missing media, invalid bundles and writable mounts. The native access tests verify the share-specific SMB grant. Supply `BICEP_CLI` if Bicep is outside the normal search path.
