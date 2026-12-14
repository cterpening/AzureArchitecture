# Reconcile a z/OS online transfer on Azure SQL

This pilot moves one CICS-style account transfer to an internal, Entra-authenticated terminal API on AKS backed by a private Azure SQL database. It compares the old and new terminal texts and the independently observed account balances after each unit of work. The example trace contains synthetic records. A business owner must capture and approve the matching source trace before accepting a migration. [Azure architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/ibm-zos-online-transaction-processing-azure) · [CICS synchronization and backout](https://www.ibm.com/docs/en/cics-tx/10.1.0?topic=process-using-exec-cics-syncpoint-rollback-command)

## Capture a source trace

1. Choose a disposable pair of accounts with integer minor-unit balances. Disable concurrent updates by other test clients and record a transaction-consistent opening balance for each.
2. Run the source terminal transactions in order. Record the originating unit ID and request data, whether the unit issued a syncpoint or backout, the exact displayed terminal result, and the committed values independently read from both accounts after each completion. Include a successful transfer, insufficient funds and an application backout after the debit step. Redeliver a known request to demonstrate how the terminal handles a lost response. An operator can use approved CICS application trace or an existing audit exit and the backend's consistent reads. The source's business semantics and literal display messages must match the pilot before comparison. [Trace input example](sample-source.json)
3. Store the raw trace under its source access controls. Generate a 32-byte random key in the source environment, expose it as hex via `TRACE_HMAC_KEY_HEX`, then run `python trace.py raw-source.json sanitized.json`. Only enumerated fields and terminal messages are retained. The utility independently HMACs request and account identifiers and rejects conflicting reuse of a request ID. Approval must cover the retained numeric amounts and terminal outcomes. Preserve the raw trace and key according to the source evidence policy.

## Run the Azure target

Deploy the parent private SQL starter using either native Terraform or Bicep, enable Entra administration and confirm the AKS VNet can resolve the database private endpoint. Use an existing private AKS cluster with OIDC and workload identity enabled. This pilot accepts only internal clients through an operator-owned HTTPS gateway or equivalent TLS termination in that network. Register an Entra v2 API audience and an application role named `ZosPilot.Transfer`. Grant that role to the authorized terminal client and use its exact v2 token audience in the API. [AKS workload identity](https://learn.microsoft.com/azure/aks/workload-identity-overview)

1. Apply either [Terraform](terraform/identity.tf) or [Bicep](bicep/identity.bicep) with the same cluster issuer. Both bind the Azure identity only to `zos-pilot/terminal`. Install [pilot.sql](pilot.sql) once in a new empty pilot database. As the SQL Entra administrator create a contained user for that managed identity and grant `EXECUTE ON dbo.ZosPilotTransfer`. Give the replay operator `SELECT` on the two pilot tables and the initial data operator `INSERT` on the account table. Use separate accounts for these roles.
2. Build the Dockerfile, push it to the cluster's approved registry and select an image digest. Set `CLIENT_ID`, `TERMINAL_IMAGE`, `SQL_HOST`, `SQL_DATABASE`, `TENANT_ID` and `TERMINAL_AUDIENCE`. Render `workload.yaml` with `envsubst` and apply it to the pilot cluster. Give the cluster pull access and configure the internal TLS gateway to reach the resulting ClusterIP Service. The application verifies the token issuer, tenant, audience, expiry and application role. Its SQL connection uses encrypted ODBC, Azure identity and a validated server certificate. [Microsoft ODBC Linux driver](https://learn.microsoft.com/sql/connect/odbc/linux-mac/installing-the-microsoft-odbc-driver-for-sql-server)
3. Install the requirements and ODBC Driver 18 on the operator host. With the Azure identity for initial loading run `python seed.py sanitized.json`. It refuses a nonempty pilot. As the separate replay identity, set `TERMINAL_SCOPE` to the API's application URI suffixed with `/.default` and run `python replay.py sanitized.json https://<private-terminal-origin>`. The runner checks both terminal reply and business rows after every request. Preserve the output and native source evidence before signing off the transfer. Use a fresh database for another shadow run.

The procedure locks accounts in a consistent order. A successful transfer updates both balances and commits its response receipt in the same transaction. A backout rolls back the staged debit to the savepoint, then records the terminal decision. A matching replay returns its earlier response without reapplying the transfer. A conflicting request ID is rejected. The supplied messages and account model apply only to this pilot.

## Local proof

Install `requests`, run a Linux Docker engine with SQL Server Developer available, and run `python tests/sql_drill.py`. It executes the production T-SQL on SQL Server 2022, serves the production HTTP handler, and submits the synthetic trace through both. It also checks a lost reply, changed request content, simultaneous retries, unapproved terminal and incorrect opening balances. The local transport uses a loopback test token and administrator-owned SQL fixture. The production deployment uses Entra for terminal and database authentication. Use `terraform test` after initialization and `python tests/identity.py` with Bicep CLI on PATH for the identity bindings. Source CICS evidence, private tenant connectivity and native load/SLA acceptance remain live checks.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
