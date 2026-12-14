# SAP whole landscape

Deploy six isolated SAP environments across a connectivity subscription, a nonproduction subscription and a production subscription. The normal entry point uses the SAP starter's SLES compute, internal load balancers, private subnets, managed identities, Key Vault and monitoring in each site. The fabric phase adds the regional gateway-transit peerings and private SAP shared-file exports. [Architecture Center design](https://learn.microsoft.com/azure/architecture/guide/sap/sap-whole-landscape)

| Environment | SID | Region | Workload subscription | ASCS / application / HANA nodes |
| --- | --- | --- | --- | --- |
| Sandbox | SBX | Primary | Nonproduction | 1 / 1 / 1 |
| Development | DEV | Primary | Nonproduction | 1 / 1 / 1 |
| Quality | QAS | Primary | Nonproduction | 1 / 1 / 1 |
| Preproduction | PRE | Primary | Nonproduction | 2 / 2 / 2 |
| Production | PRD | Primary | Production | 2 / 2 / 2 |
| Recovery | PRD | Recovery | Production | 2 / 2 / 2 |

Production and recovery share the SAP SID and have distinct local hostnames and private virtual networks. A direct, non-transitive global VNet peering carries database replication. The database NSG admits instance 00 replication ports from the partner database subnet. Both sites use their own hub gateway. The regional hubs connect to the on-premises SAP network through existing ExpressRoute gateways. Nonproduction environments have neither production database peerings nor production NFS export permissions.

Each site creates one Premium 4-TiB Azure NetApp Files pool and a 100-GiB NFSv4.1 `sapmnt-<sid>` export. Its export policy restricts access to the site's application subnet, where ASCS and the application nodes live. The regional PRD destination requests a 10-minute replication schedule from the primary PRD volume. HANA uses the starter's dedicated managed data, log, shared and backup disks. The file-volume replica covers `/sapmnt`. HANA System Replication and application-consistent database backups protect database contents independently. [SAP shared files and disaster recovery](https://learn.microsoft.com/azure/sap/workloads/disaster-recovery-overview-guide) · [Azure NetApp Files replication prerequisites](https://learn.microsoft.com/azure/azure-netapp-files/cross-region-replication-requirements-considerations)

## Prepare and deploy

Copy `example.json`. Replace the sample subscription and VNet IDs, supply both regional ExpressRoute hub CIDRs and every on-premises prefix, check the region pair against NetApp replication support and select a production HANA-certified VM size for the application's memory, IOPS and throughput. The example allocates 24 TiB of Premium pool capacity across the six sites before VM and network charges. Confirm capacity, regional proximity placement and SLES for SAP image availability. The deploying identity needs workload resource permissions and peering permission in the connectivity subscription. Set any existing Azure tagging policy values in `tags`. [Certified VM sizing](https://learn.microsoft.com/azure/sap/workloads/certifications)

Use a protected working directory outside the checkout. Commands below run from this directory in the repository. Use `terraform` or `bicep` consistently for one landscape. Keep the Terraform state and the deployment receipts for every site. For production Terraform state, configure each generated site's backend before the first plan, using a distinct state key for each tier and phase. The generator preserves backend files and provider locks. Bicep deployment requires Azure CLI with Bicep available. A local `prepare sites` needs only Python and a public SSH key.

```sh
engine=terraform
cfg=/secure/sap/landscape.json
work=/secure/sap/state
pub=/secure/sap/admin.pub
sap_landscape() {
  python landscape.py "$1" "$2" --engine "$engine" --config "$cfg" --directory "$work" --ssh-key "$pub"
}
sap_landscape prepare sites
sap_landscape plan sites
sap_landscape apply sites
sap_landscape prepare fabric
sap_landscape plan fabric
sap_landscape apply fabric
```

A site deployment records its returned VNet and workspace resource IDs in `site-outputs.json`. The fabric phase requires all six site outputs. It provisions production before recovery. Each execution processes sites serially. An interrupted deployment can be rerun in the same working directory. Terraform `apply` executes the selected phase, and Bicep `apply` runs incremental subscription deployments. Coordinate changes to an existing landscape with the owners of its state, routes and data protection relationship.

The source NetApp account owner must approve the replication relationship using the completed recovery volume ID. Inspect the destination replication status until initialization completes and the mirror is healthy. Mount each export's actual mount target on the site's ASCS and application hosts, using NFSv4.1 and the mount options for your supported SAP release. [Authorize the relationship](https://learn.microsoft.com/azure/azure-netapp-files/cross-region-replication-create-peering) · [Azure CLI replication commands](https://learn.microsoft.com/cli/azure/netappfiles/volume/replication)

```sh
az netappfiles volume replication approve --subscription "$PROD_SUB" --resource-group "$PRIMARY_RG" \
  --account-name anf-prd-production --pool-name premium --name sapmnt-prd --remote-volume-resource-id "$RECOVERY_VOLUME_ID"
az netappfiles volume replication status --subscription "$PROD_SUB" --resource-group "$RECOVERY_RG" \
  --account-name anf-prd-recovery --pool-name premium --name sapmnt-prd
```

## Acceptance

Run `python tests/check_landscape.py --bicep /path/to/bicep` to generate both engines' inputs and evaluate the twelve Bicep deployments. Six native Terraform fabric test cases cover nonproduction, production, recovery and invalid combinations. The original native and AVM SAP suites also exercise the optional cluster rules and role-specific hostnames. Run `python tests/exercise_recovery.py` with Docker for the local NFSv4 drill. Two Ganesha servers exchange a uniquely generated canary through a dedicated copy client. The test checks sandbox isolation and reads the exact bytes at the recovery site after the source stops. The fixture uses a userspace file copy. Azure owns the scheduled volume replication in the deployed fabric.

For production acceptance, use licensed SAP installation media, a supported kernel, SAP Basis configuration, HANA System Replication, SUSE cluster agents and working fencing. Configure virtual SAP names and private DNS through the regional hubs. Validate the approved client and SAP transport-management routes with the connectivity team. Cross-SID SAP RFC rules, a shared transport domain, BTP Private Link, external directory services, ASR replication of application VMs and backup vault policies depend on the customer's application and recovery policy. This deployment provisions warm application hosts in recovery. Reconcile application profiles, transports and versions on both sides before a failover exercise.

Run the following read-only checks on the corresponding licensed hosts as the relevant SAP administrator. Supply the instance, process names, peer hostnames, mounted export and independently captured source digest from the operational inventory. Repeat the checks after an approved, fenced failover and after failback. Record the last committed business transaction, recovered transaction, NetApp lag, initial outage and successful business login to measure actual RPO and RTO. [HANA high availability](https://learn.microsoft.com/azure/sap/workloads/sap-hana-high-availability) · [NetApp disaster recovery and reverse resync](https://learn.microsoft.com/azure/azure-netapp-files/cross-region-replication-manage-disaster-recovery)

```sh
python verify_site.py processes --instance 00 --process msg_server
python verify_site.py hana --hdbnsutil /usr/sap/PRD/HDB00/exe/hdbnsutil --role primary --peer hana-prd-0dr
python verify_site.py share --mount /sapmnt/PRD --file checks/recovery-canary --sha256 "$SOURCE_SHA256"
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.62 | $1,205.00 | $14,460.03 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
