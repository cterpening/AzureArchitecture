# Refactor a mainframe pricing transaction to Java and Azure SQL

This example migrates a fixed-record wholesale and retail pricing batch to a Java 17 Kubernetes Job. The SQL starter supplies the relational target, private endpoint and DNS link. Its optional pricing profile creates a user-assigned managed identity federated to one AKS service account. The reference program and shadow job produce a per-order report that operators can compare before transferring ownership. [Microsoft reference architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/general-mainframe-refactor)

## Source and target records

Supply two unblocked, fixed-length binary files, with no headers, record descriptors or newlines. Use an immutable dataset snapshot. The runnable source represents this sample business rule. For a real migration, an owner must confirm the production copybook, compiler options, code page, rounding, duplicate policy and approved source outputs.

| File | Fixed layout in source order | Relational target |
| --- | --- | --- |
| `customers.ebc` | 6-byte account ID and 1-byte tier, IBM CP037. IDs contain uppercase letters or digits. Each account occurs once. Maximum 100 accounts per cohort. | `dbo.RefactorCustomer` keys the account to its frozen wholesale (`W`) or retail (`R`) tier. |
| `orders.ebc` | 8-byte transaction ID and 6-byte account in CP037, then gross `S9(7) COMP-3` (4 bytes) and freight `S9(5) COMP-3` (3 bytes). Amounts are cents. Accepted packed signs are C/F for positive and D for negative. | `dbo.RefactorPrice` retains both input amounts, source/tier digest, return status, discount and net cents under the unique transaction ID. |

Wholesale receives 7.5%. Retail receives 2.5% when the absolute gross reaches 10,000 cents. Both round the absolute discount half-up to a cent. Freight is added after discount. A credit negates the resulting total. Unknown accounts and negative freight return distinct statuses with zero posted value. Changing a previously recorded transaction or customer tier rejects the batch. A single SQL transaction covers customer import and all orders. The database primary keys prevent duplicate insertion even with competing writers. After a transient serialization or insert conflict, retry against the same immutable inputs.

## Compare the implementations locally

From this directory run the following with Python 3 and Docker Linux containers.

```console
python tests/verify.py
python tests/check_profile.py --bicep bicep
```

The acceptance run compiles the original COBOL and Java. Only the alphanumeric fields are transliterated to ASCII for the Linux GnuCOBOL runtime. The signed packed bytes are identical on both paths. The deployed Java class reads the complete original CP037 and packed records. The fixture runs that class's import and pricing transaction against a separate Babelfish TDS server. It opens fresh JDBC connections to check the persisted results.

Eight control rows cover a half-cent discount, the retail threshold on either side, a credit, a zero gross, a maximum gross, missing account and negative freight. A second submission replays the complete input. Changed ID payload, partial final record, bad digit, bad sign and changed tier are rejected. For each mixed order batch the test puts a new valid row before the invalid row and checks rollback.

## Deploy and verify a shadow cohort

1. Provide an existing AKS cluster with the workload identity webhook and OIDC issuer enabled. Its pods must be able to reach and resolve the starter's SQL private endpoint. Supply the endpoint subnet and linked virtual network in the SQL starter. Enable the profile using the cluster's exact issuer URL in `refactor_oidc_issuer` (Terraform) or `refactorOidcIssuer` (Bicep). Export the object value of `refactor_contract` or `refactorContract` as `contract.json`.
2. As the database owner, apply [schema.sql](schema.sql) once to a dedicated shadow database. Connect as its Entra administrator, create a contained user for the emitted identity and grant only the table permissions below. Replace the bracketed example name with the identity's actual display name, `<sqlServerName>-pricing`. When resolving the identity through Microsoft Graph the SQL server identity needs the corresponding directory read permission. Record the contract's principal ID and verify the resolved identity.
3. Copy the files to a read-only PVC in namespace `refactor`. Record the source dataset identifier and both file SHA-256 digests. Freeze the dataset and master at the same cutoff. Build and push the production Dockerfile target to your registry, grant the AKS kubelet image pull permission, and use its immutable digest.
4. Render and review the Job. Its namespace and service account match the federation subject. Apply it in the intended cluster, wait for its completion, and retain the Job status. Capture the source report from the same cutoff. Export `tx_id,status,discount_cents,net_cents` from the cohort's shadow database as ASCII pipe-delimited rows without headers. For a shared shadow database, join to an independently retained list of transaction IDs for this cohort and review any additional receipt IDs written during the run.
5. Compare the two exports using the command below. Investigate every missing, extra, duplicated or differing row before moving the scheduler. Review the count and net total with the business owner. Keep the COBOL path authoritative during shadow runs and record the final accepted source watermark. At changeover pause submissions, drain preceding work, complete the last comparison and set a single target writer. For rollback, pause that writer, reconcile every transaction after the watermark and replay the confirmed outstanding IDs through the former scheduler before reopening input.

```sql
CREATE USER [sample-pricing] FROM EXTERNAL PROVIDER;
GRANT SELECT, INSERT ON dbo.RefactorCustomer TO [sample-pricing];
GRANT SELECT, INSERT ON dbo.RefactorPrice TO [sample-pricing];
```

```console
python render.py contract.json registry.example/pricing@sha256:<digest> frozen-orders close-001 > job.json
kubectl apply -f job.json
kubectl wait -n refactor --for=condition=complete job/pricing-close-001 --timeout=10m
python reconcile.py source.txt shadow.txt
```

The comparison exits unsuccessfully for malformed or duplicated rows and for differences in either direction. Its JSON records both export hashes, row counts, the source net and mismatching transaction IDs. Production sign-off includes source-system execution with the licensed compiler, Azure SQL against the selected compatibility level, and a real AKS run through private DNS, TLS, token exchange and the approved SQL grants. The local fixture exercises runtime logic and TDS with an isolated test login.
