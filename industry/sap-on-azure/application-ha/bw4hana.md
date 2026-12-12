# SAP BW/4HANA annual transaction reporting

The deployment profile places the BW application on its own SAP SID and shared NFS export, with two private application servers and Web Dispatchers, a fenced ASCS/ERS pair, and two fenced HANA VMs. It follows the small production configuration in the reference architecture. This profile combines the dispatcher and application roles on the two application VMs and uses Azure ARM fencing in place of an iSCSI fencing device. The three tiers keep their own availability sets. Use an existing routed hub to connect the corporate network over ExpressRoute or VPN. [Architecture Center design and request workflow](https://learn.microsoft.com/azure/architecture/reference-architectures/sap/run-sap-bw4hana-with-linux-virtual-machines)

1. From the normal native or AVM Terraform directory, supply the SSH public key and run `terraform plan -var-file=../application-ha/bw4hana.tfvars.json`. For either normal Bicep entry point, supply `bw4hana.parameters.json` and the SSH public key. Reserve the addresses, adjust the isolated SAP subnet and choose VM/disk capacity based on the BW workload's sizing report. The sample assumes a separate workload network if deployed alongside the S/4HANA sample.
2. Prepare the existing NFSv4.1 export, private DNS, licensed operating system, software and PSEs as described in [SAP application high availability](README.md). Install BW/4HANA and register its application instances with the exported BW-specific central-services endpoints. Apply the central-services configuration and complete [HANA replication and fencing](../hana-scale-up/README.md).
3. In the BW modeling tools, publish a query restricted to the reporting InfoProvider. Configure the fiscal year dimension as a four-character string and the transaction count key figure as the number of unique posted transactions. Publish that query for OData access and activate its generated service in SAP Gateway. Give a read-only service identity access to the required years. Record the generated entity and field names from its `$metadata`. [SAP BW/4HANA OData query configuration](https://help.sap.com/docs/PRODUCT_ID/107a6e8a38b74ede94c833ca3b7b6f51/96d45db30ea74b5693e6da41710da8f4.html)

## Verify the reporting path

Use the source ledger or approved business control totals to obtain the expected transaction count for at least two closed fiscal years. From a corporate client, export a short-lived read-only `SAP_ACCESS_TOKEN` and run the client against the private DNS name. Replace all example identifiers with the published query's metadata.

```sh
python verify_bw.py --origin https://bw.example.internal --ca corporate-ca.pem \
  --service ZBW_TRANSACTIONS_SRV --entity AnnualVolumeSet \
  --year-field FiscalYear --count-field TransactionCount --year 2025 --expected 3
```

The client verifies the TLS certificate and requires one complete result row for the requested fiscal year. Missing periods, mismatched totals, unexpected additional rows and incomplete paginated responses fail the check. Repeat the query during a planned Web Dispatcher drain, central-services failover and HANA primary recovery, and verify actual Power BI or SAP client refreshes and measured recovery times from the corporate network.

`python tests/check_deployment.py --product bw4hana` evaluates both Bicep implementations. The normal Terraform tests cover the same optional profile. `python tests/exercise_service.py` starts a real TCP load balancer, two TLS application peers and PostgreSQL 17 on a separate internal network. The application fixture executes a parameterized grouped SQL query over authenticated TLS to a read-only database role. The four synthetic source transactions span two fiscal years. The drill verifies distinct totals, rejection of an incorrect reconciliation, an absent year, an invalid identity, a valid read after losing a peer, and service unavailability when the database stops. SAP Gateway, the licensed BW analytics engine, Azure fencing and the corporate circuit require a provisioned landscape for acceptance.
