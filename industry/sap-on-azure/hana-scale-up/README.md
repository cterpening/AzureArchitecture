# Fenced scale-up HANA on SUSE

Enable a primary/secondary HANA instance on two SLES for SAP VMs in the starter's database subnet. Each VM has independent managed disks for HANA data, log, shared and backup, plus its operating system disk. The existing Azure Standard Load Balancer has a private floating frontend and directs new database connections to the node answering the instance 00 TCP probe on 62500. The two-node cluster uses synchronous HANA system replication, SUSE SAPHanaSR-angi agents, Pacemaker and Microsoft Azure power fencing. The optional read-enabled secondary in the reference design is outside this write-endpoint profile. [Architecture Center design](https://learn.microsoft.com/azure/architecture/reference-architectures/sap/run-sap-hana-for-linux-virtual-machines)

## Azure deployment

Use the normal SAP Terraform or Bicep deployment with `enable_ha = true` and `fence_hana = true` or `enableHa = true` and `fenceHana = true`. Supply the production SAP SID, SSH public key, certified HANA VM size, and disk capacity and performance sized for the workload. If the primary and recovery region share a SID, give their `site_code` or `siteCode` distinct two-character values. Creation of the two custom roles and their assignments requires RBAC administration on the workload resource group. ExpressRoute and private DNS are provided by the landing zone. Confirm HANA and SLES version compatibility, fault domain availability and storage throughput against the actual region and SAP-certified VM. [Sizing and certifications](https://learn.microsoft.com/azure/sap/workloads/certifications) · [Azure HANA storage configurations](https://learn.microsoft.com/azure/sap/workloads/hana-vm-operations-storage)

Each node's system-assigned identity can read VM information in its SAP resource group for fence-agent discovery, and power off or start only its peer VM. The database NSG admits Corosync UDP 5405 only from its database subnet and the TCP 62500 health probe only from Azure Load Balancer. The fencing profile uses secure unicast Corosync membership. Give the fence agents network access to Azure Resource Manager, IMDS and an appropriate resolver.

Capture the actual deployment output. Terraform users can save `terraform output -json hana_cluster`. Bicep users can save the `properties.outputs` object of the subscription deployment. The renderer accepts either, as well as the complete Terraform output map. The checked-in example is for the offline exercise.

```sh
python render_cluster.py --outputs /secure/sap/deployment.json --directory /secure/sap/hana-cluster
```

## Licensed guest configuration

1. Install the same supported HANA 2.0 revision on both scale-up hosts. Attach and format the provisioned volumes according to the SAP sizing plan, mount the designated data, log, shared and backup XFS devices, and confirm persistent hostnames and name resolution between nodes. Enable SAP's log backup mode, take a successful full backup of SYSTEMDB and the tenant, and copy the system PKI's SSFS data and key using the protected SAP procedure before registering the secondary. Maintain application-consistent and off-VM backups in addition to the local backup mount. [HANA system replication on SLES](https://learn.microsoft.com/azure/sap/workloads/sap-hana-high-availability)
2. Preview `python configure_hsr.py enable-primary --outputs deployment.json` on the primary and `python configure_hsr.py register-secondary --outputs deployment.json` on the secondary. Run with `--execute` as `<sid>adm` in the approved installation window. Registration stops only the named secondary instance, registers it against the primary using synchronous log replay, and restarts it. Check both HANA sites and the replication status before proceeding.
3. Install the supported SLES HA packages, Azure fence agent, SAPHanaSR-angi and resource agents. Prepare the vendor's `susHanaSR` system replication hook with its constrained sudoers permissions on both nodes and check its trace output. Configure the supported `susChkSrv` hook and alert fencing where required by the selected HANA/SUSE release. Review these release-specific commands with the SAP administrator. Keep HANA's independent VM auto-start disabled while Pacemaker owns the resource. [SUSE setup and HANA hooks](https://learn.microsoft.com/azure/sap/workloads/sap-hana-high-availability) · [SLES Pacemaker and Azure fencing](https://learn.microsoft.com/azure/sap/workloads/high-availability-guide-suse-pacemaker)
4. On a dedicated new cluster, provision the same securely generated Corosync authkey on both members, install the generated `corosync.conf` and start the cluster services. Verify that the two nodes are online and that node IDs match the deployed configuration. The crypto-enabled configuration requires an authkey. Preserve the existing cluster configuration when extending a live system.
5. While the cluster is in maintenance, merge the generated changes through the normal cluster tool. Verify the configured fence agent can read and fence the intended **peer** during an approved test, and that both host identities discover the VMs and cannot power-cycle themselves. Release maintenance mode only after active HANA synchronization, hooks and fence testing have passed.

```sh
crm configure property maintenance-mode=true
cibadmin --modify --scope configuration --xml-file /secure/sap/hana-cluster/configuration.xml
crm_verify --live-check
crm status
crm configure property maintenance-mode=false
```

The IP/probe group is colocated with the promoted HANA controller. The cluster requires fencing, waits for both nodes at first startup, and permits one promoted member. Automatic registration of the former primary is disabled. Validate the recovered host and its data before re-registering it.

## Verification

`python tests/check_deployment.py --bicep /path/to/bicep` evaluates the native and AVM Bicep templates and verifies that an identity's power grant is scoped specifically to the other VM. The original Terraform suites exercise the same optional profile and reject a single-node fenced deployment. `python tests/exercise_cluster.py` exercises the generated cluster configuration with the real Pacemaker scheduler. It injects online membership and the promotion scores normally provided by the SUSE HANA agents. It verifies the fencing dependency in the actual transition graph, the VIP and probe moving to the promoted secondary, and the refusal to publish an ineligible secondary. The offline scheduler does not operate the Azure power API or run the licensed HANA agents.

The optional `python tests/exercise_replication.py` drill starts two real PostgreSQL servers. It checks a synchronous remote-apply commit on a read-only secondary, shuts down the source, promotes the secondary and verifies both the last committed record and a new write. It exercises database recovery semantics independently of the licensed HANA installation.

On the live primary, use a read-only HANA secure-store key pointing to the private load-balancer endpoint, with TLS validation configured in the HANA client. Run `python check_primary.py --hdbsql /path/to/hdbsql --hdb-settings /path/to/HDBSettings.sh --userstore-key HANA_PRIMARY`. Have the SAP team commit a uniquely identifiable test transaction in an approved test schema, record its timestamp, and capture `systemReplicationStatus.py` while synchronized. Exercise an approved host failure, confirm the old primary is fenced in the Azure activity log before promotion, reconnect using the same virtual name, and retrieve the exact test transaction. Measure recovery time and replication loss with the application's actual traffic and repeat the checks after the documented failback.
