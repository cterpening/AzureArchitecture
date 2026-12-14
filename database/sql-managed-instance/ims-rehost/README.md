# Raincode IMSql pilot on Azure SQL Managed Instance

The pilot supplies a two-level IMS database definition, a program specification block (PSB), a COBOL transaction probe, its JCL and an isolated SQL Managed Instance database for the Raincode-generated schema. The probe inserts two customer roots and three order children, traverses each parent, holds and replaces one negative packed-decimal amount, then reads both branches again. Its job output records the operation, PCB return code, logical key and amount. [Azure architecture](https://learn.microsoft.com/azure/architecture/example-scenario/mainframe/rehost-ims-raincode-imsql) · [Raincode IMSql guide](https://raincode.com/docs/IMSql/UserGuide/UserGuide.html)

## Rehearse the licensed migration

1. Provision a private SQL Managed Instance using the parent Terraform or Bicep starter. Apply either [Terraform](terraform/database.tf) or [Bicep](bicep/database.bicep) in this directory to create a disposable `IMSPilot...` database. Supply the managed instance's actual region in Bicep. Select a database and IMS database descriptor name dedicated to this run. The probe inserts its seed records and requires a fresh data store. Protect the source and target production databases from the test job's credentials.
2. On the source test IMS system, generate the [DBD and PSB](source/) through the site's DBDGEN/PSBGEN and catalog/ACB process. Allocate the pilot HISAM datasets and use the site's approved IMS batch procedure and load libraries for [IMSPILOT.jcl](source/IMSPILOT.jcl). Compile IMSPILOT.cbl with the site's IBM IMS COBOL interface. Retain the full source spool with its return code and every `RCIMS|` line. For a real migration substitute approved DBDs, PSBs and transactions and independently capture their source outputs.
3. On an entitled Raincode worker with access to the private MI and installed IMSql, COBOL compiler, JCL runtime and compatible .NET SDK, run `python vendor.py IMSPilotTrial ./generated-trial`. The helper invokes the vendor's `IMSql.DbGenerator`, `IMSql.Psb` and `dotnet build`. It generates schema only for an existing pilot database and verifies the SQL script, DbContext assembly and translated PSB. Review the generated script, confirm the selected catalog and apply it to that empty pilot using the authorized database deployment identity.
4. Compile [IMSPILOT.cbl](source/IMSPILOT.cbl) using the installed Raincode COBOL compiler in the site's IMS/EBCDIC profile. Put the compiled program, DbContext assembly and translated PSB in the Raincode runner's assembly search directories. Configure the site's IMS plan mapping to the pilot SQL database, encrypted SQL connection and runtime identity in the worker's protected configuration. Submit the supplied DFSRRC00 JCL through the configured Raincode JCL delivery mechanism. The runtime identity needs only the permissions required by the generated schema and calls. [Raincode compiler](https://raincode.com/docs/Compiler-document/UserGuide/StackUserGuide.html) · [Raincode JCL](https://raincode.com/docs/BatchUserGuide/JCLUserGuide.html)
5. Run `python compare.py source-job.txt target-job.txt`. The comparator checks call-by-call order, status and returned values. The sample has 17 calls. The orders of the other customer must stay unchanged after the update. A missing segment and an exhausted parent traversal both give the sample's observed `GE` status. Preserve both spools, compiler/runtime versions, mapping and exit codes for acceptance. An abnormal job termination or a missing final observation invalidates the evidence. [IBM IMS database call status codes](https://www.ibm.com/docs/en/ims/15.4.0?topic=codes-database-calls-dli-status)

## Local proof

With Linux Docker, run the following from this directory. The build installs the open-source GnuCOBOL compiler. The test compiles the same COBOL member, routes its DL/I calls to a fixture backed by SQLite, and stores EBCDIC display fields and original signed packed-decimal bytes. It checks distinct children with the same local key under two parents, positioning, replacement and absence, and deliberately rejects a differing status. The local fixture implements the call shapes used here. The source IMS and licensed IMSql job outputs must still be observed for real equivalence.

```sh
docker build -f tests/Dockerfile -t ims-probe-test .
docker run --rm --network none -v "$PWD:/pilot:ro" ims-probe-test
```

Run the two mock Terraform plans after initialization and `python tests/database.py` with Bicep on PATH for database targeting and offline vendor-argument checks.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
