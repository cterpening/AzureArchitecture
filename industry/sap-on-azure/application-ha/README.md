# Private S/4HANA application availability

For the BW/4HANA deployment profile and authenticated annual transaction-volume query, follow [BW/4HANA reporting](bw4hana.md).

This opt-in profile adds two SAP central services VMs in an availability set across fault domains with separate private ASCS and ERS virtual endpoints. Two SAP application VMs also host Web Dispatchers and share a third, private HTTPS endpoint. The database uses the starter's fenced, synchronous scale-up HANA pair. Corporate clients reach the private frontend through an existing routed ExpressRoute or VPN connection. The source prefixes identify the client networks as observed at the Azure application subnet. [S/4HANA reference architecture](https://learn.microsoft.com/azure/architecture/guide/sap/sap-s4hana)

## Deploy

Under the normal `terraform` or `AVM_Terraform` directory, supply the production SSH public key and run `terraform plan -var-file=../application-ha/s4hana.tfvars.json`. The same profile is under `s4hana.parameters.json` for the normal `bicep/main.bicep` and `AVM_Bicep/main.bicep` deployments. Supply `adminSshPublicKey` separately. Adjust the SID, project name, client prefixes, private addresses and shared export to the actual landscape. Reserve the web and ERS VIPs and a static address for each dispatcher. The ASCS ILB address is returned after deployment. Each cluster node's managed identity has power control scoped to its peer and discovery permission on the workload resource group.

Before installing the application, provision the site's HA NFSv4.1 share using [the landscape storage deployment](../landscape/README.md) or an equivalent supported provider, with export access for all participating VMs. On the export, prepare `instances/ASCS00` and `instances/ERS01` with the installation owner and group. Mount the common SAP directory at `/sapmnt/<SID>` on every participating host. Reserve the instance subdirectories for Pacemaker. Use appropriately sized SAP-certified HANA and application VMs, supported SLES for SAP images, packages, subscriptions and installation media for the chosen product release.

Export `terraform output -json` or the ARM deployment's `properties.outputs`. Render the app-tier configuration from those deployment outputs and complete the [separate HANA replication and cluster installation](../hana-scale-up/README.md) using the same outputs.

```sh
python render_ensa2.py --outputs outputs.json --directory central-services
```

Create private DNS records for `<sid>ascs` and `<sid>ers` using their exported virtual addresses. Register the private user-facing name against the web VIP and provision a trusted TLS server identity for that name on each dispatcher. Install central services with SWPM and ENSA2 support using those virtual names. Merge the generated profile fragments into the corresponding SAP profiles, keeping any required release-specific and existing numbered entries. The fragments specify both enqueue ports, the HTTPS message-server discovery port and encrypted application routing. Install each SAP Web Dispatcher, register the application servers with ASCS, configure HTTPS service ports on the application instances, and distribute the CA trust chains and SAP PSEs. Grant the required privileged-port binding for the dispatcher service account. Configure the probe path `/sap/public/ping` to answer HTTP 200 to Azure Load Balancer without customer credentials. Limit that anonymous response to the readiness service. [Web Dispatcher SSL settings](https://help.sap.com/docs/ABAP_PLATFORM_NEW/683d6a1797a34730a6e005d1e8de6f22/493e9e2382a33e90e10000000a42189c.html)

On both central services nodes, install SUSE HA, Corosync, Pacemaker, the SAP and Azure resource agents, and the Azure ARM fence agent with managed-identity support. Configure the two matching physical hostnames, shared Corosync authentication key, generated `corosync.conf`, private name resolution, host time synchronization and Azure management connectivity. Disable competing instance autostart on the physical nodes. For a new, dedicated central-services cluster, bring both members online and confirm quorum. Save the current CIB, enable maintenance mode, import the generated XML and verify it against live membership.

```sh
cibadmin --query > central-services/before-import.xml
crm configure property maintenance-mode=true
cibadmin --modify --scope configuration --xml-file central-services/configuration.xml
crm_verify --live-check
crm status
```

Confirm peer grants, DNS, NFS mounts and an actual fencing operation under the site's change procedure before releasing maintenance mode with `crm configure property maintenance-mode=false`. The generated ENSA2 groups prefer separate hosts and may share the surviving host following fencing. [Microsoft SUSE ENSA2 installation and HA guide](https://learn.microsoft.com/azure/sap/workloads/high-availability-guide-suse?tabs=lb-portal,ensa2)

## Verify

Run `python tests/check_deployment.py` with Bicep in PATH for the two normal Bicep entry points. The Terraform native and AVM suites exercise the equivalent deployment through `terraform test`. With Docker, build the scheduler image with `docker build -t sap-hana-pacemaker:local ../hana-scale-up/tests`, then run `python tests/exercise_ensa2.py` and `python tests/exercise_service.py`. The first runs the real Pacemaker scheduler against the generated production configuration and a simulated node loss. The second starts HAProxy and two real TLS listeners backed by synthetic SQLite records. It checks the partner read through the load balancer after removing one listener, a missing record, unauthorized access and rejection of an untrusted certificate. These tests use an OData contract fixture and simulated cluster membership.

For live application acceptance, activate the SAP Gateway Business Partner service, issue a restricted read-only token for a seeded test business partner and export it as `SAP_ACCESS_TOKEN`. From the corporate client, run `python verify_service.py --origin https://sap.example.internal --ca enterprise-ca.pem --partner 100001`. Exercise an approved ASCS owner failure, capture the Azure fence and Pacemaker timestamps, confirm ERS retained its enqueue lock state, then repeat the business read through the same user-facing name. Independently drain a dispatcher and repeat the read. Record Fiori login and a licensed application transaction, guest and database recovery, and actual RPO/RTO in the target landscape. [SAP Business Partner read API](https://help.sap.com/docs/SAP_S4HANA_CLOUD/3c916ef10fc240c9afc594b346ffaf77/85043858ea0f9244e10000000a4450e5.html)
