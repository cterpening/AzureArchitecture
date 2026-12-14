# SAP NetWeaver with Oracle Data Guard

This independent companion places a production SAP-on-Oracle host layout in existing private subnets. Each of two availability zones receives a Web Dispatcher, an application server, a central-services cluster host, an Oracle database host and a Data Guard observer host. The two database hosts receive separate Premium SSDs for data, two redo log members and recovery. The hosts use pinned Linux gallery images, SSH keys, managed identities, managed boot diagnostics and VM metrics. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/sap-production) · [Oracle DBMS deployment for SAP workloads](https://learn.microsoft.com/en-us/azure/sap/workloads/dbms-guide-oracle)

## Plan the host layout

Deploy [main.tf](main.tf) as a standalone Terraform root or deploy [main.bicep](main.bicep) at resource-group scope. Supply the application, database and observer subnet IDs, region, two distinct zones, resource prefix, Log Analytics workspace ID, administrator's SSH public key and role profiles. Each of the five profile entries selects the approved VM SKU and an immutable Azure Compute Gallery Linux image version. Set capacity in GiB for `data`, `redo_a`, `redo_b` and `recovery`. The fixed LUNs are 0, 1, 2 and 3 respectively. Size for aggregate IOPS, bandwidth, latency and the SAP workload; large deployments may need more striped disks than this layout. The placement tests provide complete fixture inputs. Review replacements when changing a role's image, zone, disk geometry or host naming. [Terraform example inputs](tests/placement.tftest.hcl)

The operator supplies existing private networking with identity, DNS, time, management and hub routing, plus the production ingress and central-services cluster's virtual addresses. Provide a zone-redundant, SAP-supported NFS deployment for `/sapmnt` and `/usr/sap/trans`, backup storage, cluster fencing and an appropriate internal load balancer for ASCS/ERS. Configure the database/app and observer/database SQL*Net rules for the selected listener ports. Protect SAP management interfaces separately. The companion creates compute, disks and NICs. SAP application configuration and cluster addresses must be in place before acceptance. [SAP on Azure landscape](../landscape/README.md)

Select a supported SAP NetWeaver/Business Suite release, kernel, Oracle Database Enterprise Edition release and RU, Oracle client, Linux image, virtualization and HA stack from the SAP Product Availability Matrix and applicable SAP Notes. Validate the exact SKU/OS, support-subscription and Oracle BYOL terms with the owners. Install ASCS/ERS and its cluster, Web Dispatcher and application instances. Set up Oracle data files, mirrored redo and Fast Recovery Area on the chosen disks. Enable Data Guard broker, synchronous redo and a physical standby. Use role-based application services, two independent observer processes and the appropriate failover policy. Confirm both environments use the same service alias and SAP system identity during transition. Protect a recoverable RMAN backup separately. [Oracle Data Guard broker](https://docs.oracle.com/en/database/oracle/oracle-database/19/dgbkr/) · [SAP Product Availability Matrix](https://support.sap.com/en/release-upgrade-maintenance/pam.html)

## Licensed planned transition

1. Use the SAP application to commit a uniquely identifiable pilot business record. Use an authorized, read-only SAP Gateway OData V2 single-entity URL that returns that object, including its key and stable business values. A site can use its own pilot document service or an existing approved business service. Do not write directly to SAP-owned Oracle tables.
2. In the SAP/Oracle operator environment install the Python dependencies from the existing Oracle migration companion. Set `SAP_PILOT_BEARER` to the pilot user's short-lived SAP Gateway token. Set `ORACLE_PROOF_DSN`, `ORACLE_PROOF_USER`, and `ORACLE_PROOF_PASSWORD` from the secret store to the same role-aware Oracle service used by SAP. Configure trusted TLS on both clients. Grant the observer only the database metadata reads needed for `V_$DATABASE` and `V_$ARCHIVE_DEST_STATUS`. The pilot expects maximum availability or maximum protection, an open read/write primary and a valid synchronized physical redo destination with no gap. Run two advancing standby lag samples with the existing [Oracle lag probe](../../../hybrid/azure-migrate/oracle/rehearse.py). [Oracle destination-state fields](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/V-ARCHIVE_DEST_STATUS.html)
3. Capture SAP process health from both central-services and application hosts with the [SAP process probe](../landscape/verify_site.py) and the site's expected process names. Record the broker and observer health, SAP system log, database unique names, release versions and the source document identifier. The example URL below represents a site-provided service. Use the actual entity, fields and identifiers in your system.

```bash
python -m pip install -r ../../../hybrid/azure-migrate/oracle/requirements.txt
common=(--sid PRD --url "https://sap.example.test/sap/opu/odata/sap/ZPILOT_SRV/Receipts('PILOT17')" \
        --key Receipt --value PILOT17 --field Currency --field NetAmount --members PRDA PRDB)
python continuity.py capture "${common[@]}" --output before.json
python continuity.py monitor "${common[@]}" --baseline before.json --output after.json --timeout 900 --interval 5
```

4. Start the monitor before the authorized DBA's planned switchover. The monitor polls the SAP record and role-aware Oracle connection until the standby is primary, the old primary is a synchronized standby, and both report the original DBID and exact SAP business-field digest. Compare SAP process health again, reopen the document in the SAP client and post an independently authorized test transaction through the application. Confirm cleanup and failback with the owners. `seconds_to_confirm` includes operator time and synchronization; `unhealthy_samples` counts unsuccessful paired probes. Use application transaction telemetry to measure actual user-visible outage. Save broker logs separately to evaluate observer fast-start failover.

## Local verification

- Run `terraform init -backend=false` and `terraform test`, then `python tests/test_infrastructure.py --bicep <bicep-cli>`. These verify ten private zonal hosts, eight dedicated Oracle disks, observer placement, image versions and metrics.
- Run `python -m unittest discover -s tests -p test_site.py -v` with python-oracledb installed. It exercises role swaps, changed SAP fields, wrong DB identity and out-of-sync destination rejection.
- With a disposable Oracle Database Free PDB listening only on loopback, set `ORACLE_PROOF_DSN=127.0.0.1:<port>/FREEPDB1` and `ORACLE_PROOF_SYSTEM_PASSWORD` in the local test environment. Run `python -m unittest discover -s tests -p test_oracle.py -v`. The test creates uniquely named disposable schemas, commits three lines, performs an Oracle Data Pump export and import, and rereads the restored fields from an independent HTTP endpoint. Recreate the disposable local instance after testing. It also checks that Oracle Free fails the live Data Guard primary gate. Licensed SAP Gateway, Data Guard physical redo/observers, NFS, ASCS clustering and user-facing recovery require the site test.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $210.24 | $6,394.88 | $76,738.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
