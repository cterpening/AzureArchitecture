# Migrate an AIX case-document lookup to RHEL on Azure

A case worker retrieves a scanned image or notice through a database record. This profile migrates that lookup from a frozen Db2/NAS pair to a private RHEL 9 application VM, Azure SQL and Azure NetApp Files. Each receipt records the case, document, relative filename, byte count and SHA-256. The sample contains synthetic records. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/unix-migration/migrate-aix-azure-linux)

## Capture the source

1. Inventory the AIX release, 32/64-bit JVM, approved Db2 JCC driver and dependencies, database schema, file ownership and encoding, NFS mount, current case count and recovery point. IBM's Java 8 supports this portable implementation. The target rebuild uses Java 17 on RHEL 9. Native libraries, MQ, the presentation tier and regional failover require separate qualification. [IBM Java on AIX](https://www.ibm.com/support/pages/java-sdk-aix)
2. On the frozen Db2 copy, expose a read-only view named `CASE_DOCUMENT` with `CASE_ID`, `DOC_ID` and `FILE_PATH`. Map one stable case/document pair per object to a relative POSIX path in the NAS copy. Expose one `SNAPSHOT_ID` row in `MIGRATION_MARKER` naming the coordinated database/NAS recovery point. The reader accepts ASCII identifiers and paths. Inventory other characters, archive formats, linked objects and access requirements before extending the contract.
3. Build `javac --release 8 -d classes CaseReader.java` on a build host. Transfer the class and `capture-aix.sh` to AIX. Set `JAVA_HOME`, `CASE_CLASSES`, `DB2_JDBC_JAR`, `CASE_JDBC_URL` and the source reader credentials through the site's secret mechanism. Run `sh capture-aix.sh /nas/case-documents /secure/evidence/run-007`. Use a fresh protected directory. The command captures the actual OS/JVM inventory and emits the receipt only after reading every linked object. Retain the frozen source service, database and NAS for rollback.

## Provision the target

Terraform accepts the optional `aix_case_reader` object. Set the corresponding Bicep `aixCaseReader` parameters in either Bicep entry point. An existing application subnet in the deployment region needs connectivity to the ANF delegated subnet, the private SQL endpoint and its DNS zone. Reserve distinct private addresses for the new reader VM and the existing import host. Permit NFSv3, the required RPC services and TLS database connections from the designated hosts through your private network. Use Bastion or a private administrator route for SSH. The starter creates a static private NIC, a Trusted Launch RHEL 9 VM with system identity and a separate `case-documents` NFSv3 volume. Keep adequate available capacity in the pool for both volumes. [RHEL image version lookup](https://learn.microsoft.com/en-us/azure/virtual-machines/workloads/redhat/redhat-images) · [Private Azure SQL starter](../../../database/sql-database-security-module/README.md)

```hcl
aix_case_reader = {
  app_subnet_id  = "/subscriptions/<subscription>/resourceGroups/<network-rg>/providers/Microsoft.Network/virtualNetworks/<application-vnet>/subnets/<reader-subnet>"
  reader_ipv4    = "10.40.2.5"
  importer_ipv4  = "10.40.2.8"
  image_version  = "9.0.2022090613" # Replace with the approved exact version available in the region.
  ssh_public_key = "<administrator public key>"
}
```

Bicep uses `appSubnetId`, `readerIPv4`, `importerIPv4`, `imageVersion` and `sshPublicKey`. Reader and importer exports each allow one /32. The reader is read-only. To initialize POSIX ownership on a fresh volume, enable `bootstrap_importer_root` or `bootstrapImporterRoot` temporarily. From the sole importer, create the document directories and assign the migration UID and reader GID. Disable bootstrap and verify root squash before transferring frozen NAS bytes with the site's binary-preserving transfer process. Mount the RHEL reader share with `ro,hard,vers=3,nosuid,nodev,noexec`. Verify the app account can read a known image and cannot create a file. Keep the reader mount immutable throughout the comparison.

## Load and compare

1. In a fresh private Azure SQL database, install [schema.sql](schema.sql). Give the importer SELECT/INSERT on both tables. Create a contained Entra database user for the VM system identity returned by the deployment and grant it SELECT on both tables. Supply the intended default schema. Restrict the public network path and check private DNS from the reader. Keep the original source receipt in controlled storage.
2. Build the release with `docker build --target production -t case-reader:release .`, scan and publish the site-approved digest to your private registry. The Linux runtime includes Microsoft's JDBC driver and Azure Identity. Set `CASE_JDBC_URL` to `jdbc:sqlserver://<server>.database.windows.net:1433;databaseName=<db>;encrypt=true;trustServerCertificate=false;authentication=ActiveDirectoryManagedIdentity` on the reader. Configure the importer with its own scoped database identity. Allow its container to reach that host's managed identity endpoint when using managed identity. Driver versions and source encoding choices belong in the cutover record.
3. On the importer, mount the source receipt at `/input/source.tsv` and run `java -cp '/app:/app/lib/*' LoadIndex /input/source.tsv` inside the release image. This imports the document index and marker in one serializable transaction. Retrying the same index verifies existing links. A different target index or recovery point stops the load. File bytes travel separately on the private NAS transfer path.
4. On RHEL, mount the archive read-only at `/archive` and a protected writable receipt directory at `/evidence`. Run the container entrypoint with `/archive /evidence/target.tsv`. Then run `python compare.py source.tsv target.tsv` on the two retrieved receipts. A zero exit means both snapshots and every case/document key, path, byte length and digest match. A missing file aborts capture. Protect both receipts because they contain document identifiers and paths.
5. Exercise the original and replacement application queries using approved accounts, set a measured latency budget, confirm rollback routing, and obtain the actual AIX and RHEL Azure evidence before switching traffic. A mismatch leaves the source serving requests while the operator repairs or rebuilds the staged target. Writes after cutover require a separately agreed reverse synchronization and recovery point.

## Local verification

`python tests/verify.py` creates an isolated Docker network and removes its containers afterward. It runs a Java 8 build on IBM Semeru with an embedded Derby source and frozen PDF/PNG fixtures, then a separate Java 17 build on Red Hat UBI 9 against a Babelfish TDS endpoint. It transfers the database index, retries the import, independently reads the copied files, and checks remapped links, corrupted bytes, a missing file and a different snapshot. The source capture on licensed AIX/Db2, the managed Azure SQL endpoint, RHEL VM, ANF permissions, private routing and service latency require a live environment. [Babelfish isolation behavior](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/babelfish-transaction.html)

`terraform test` in each Terraform variant checks the private RHEL target, export rules and invalid inputs. `python ../bicep/tests/validate_aix.py` checks both Bicep variants with default, enabled, bootstrap and rejected configurations.
