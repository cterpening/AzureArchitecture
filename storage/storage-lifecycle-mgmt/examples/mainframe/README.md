# Binary mainframe archives and file replication

The [mLogica LIBER*IRIS pilot](liber-iris/) adds block-level transfer recovery and independently checks converted SQL rows against a z/OS copybook.

Use a transfer host with approved SFTP access to the source and an Entra identity with access to the archive account. The archive and restore commands preserve the original bytes. The optional conversion publishes UTF-8 NDJSON for Azure consumers while keeping the original available for a mainframe restore. The workflow supports fixed-length (FB) records with no block or record descriptor words. [Microsoft binary archive architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/move-archive-data-mainframes) · [Microsoft file replication and conversion architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/mainframe-azure-file-replication)

## Set up storage and identity

Set the Terraform `mainframe_archive` object to a globally unique `account_name` and the transfer identity's `principal_id`. In Bicep, set `mainframeArchive` with `accountName` and `principalId`. Either option creates a separate general-purpose v2 account with GRS, versioning, 30-day soft delete and two private containers. The transfer principal has Blob Data Contributor on each container. The starter's existing lifecycle deletion rules apply to its original account only. Choose the archival retention term, immutability, network restrictions and recovery policy with the data owner. These resources incur storage, replication and transaction charges. Each operator who can read raw files or change role assignments must be authorized for the data.

Install `requirements.txt` in a Python virtual environment. The transfer host needs local temporary space for a full verified copy and, during conversion, the output. Supply a stable dataset generation, its record length from the source catalog, and its CCSID and copybook layout from the application owner. Transfer a closed generation or snapshot. SFTP alone cannot make a consistent snapshot of a file still being written.

## Receive and return an archive

Obtain the host key independently from the SFTP administrator, store it in a known-hosts file and supply the private key through a protected path. The transfer identity must also be available to the Azure SDK. The example uses a USS or staging path that already contains the binary dataset. Source-side allocation, catalog attributes and transfer from an MVS dataset to USS depend on its record format and access method.

```sh
python sftp_transfer.py receive --account <account> --host <sftp-host> --user <user> --known-hosts <known-hosts> --ssh-key <key-path> --dataset FIN.LEDGER --generation G0001V00 --remote-file /exports/ledger.fb --lrecl 12
python sftp_transfer.py return --account <account> --host <sftp-host> --user <user> --known-hosts <known-hosts> --ssh-key <key-path> --dataset FIN.LEDGER --generation G0001V00 --remote-file /restore/ledger.fb
```

The transfer stores the binary object by SHA-256, reads it back to verify the digest and byte count, then commits a create-only manifest for the dataset generation. The manifest records LRECL and record count. A restart can reuse an already verified object. Reusing a generation with different bytes or record attributes fails. An interruption before publishing the manifest can leave an unreferenced content blob. Review these separately under the approved retention policy. SFTP restore verifies a temporary file before a standard non-overwriting rename. An identical destination is accepted on replay and a conflicting destination is preserved.

For a file already staged on a managed host, the same archive and restore are available directly. The local restore destination must support same-directory hard links.

```sh
python transfer.py --account-url https://<account>.blob.core.windows.net --dataset FIN.LEDGER --generation G0001V00 archive ledger.fb --lrecl 12
python transfer.py --account-url https://<account>.blob.core.windows.net --dataset FIN.LEDGER --generation G0001V00 restore returned.fb
```

## Publish records for Azure consumers

```sh
python transfer.py --account-url https://<account>.blob.core.windows.net --dataset FIN.LEDGER --generation G0001V00 convert layout.json
```

The checked-in [layout](layout.json) defines an eight-byte EBCDIC account and a four-byte signed packed decimal with two fractional places. The converter supports CP037 and CP500 text and packed fields with C, D or F sign nibbles. Decimal strings preserve scale. Validate the layout against the real copybook before processing customer files. The program rejects unsupported field types, invalid packed digits and trailing partial records. It publishes the converted file only after every record passes, using a separate container and the layout digest in its name. Variable-blocked records, copybook parsing, GDG catalog management, source deletions and bidirectional conflict resolution require other tooling.

## Reconcile an initial load and incremental balances

The `load-ledger` command implements the fixed-record file path in Microsoft's mainframe data modernization architecture. It uses the archive account, containers and identity provisioned by this starter. The source layout is the checked-in CP037 ledger copybook mapping. Each record supplies an eight-byte account key and a signed packed balance with two decimal places. The JSON target stores one current balance per account in integer cents. [Modernize mainframe and midrange data](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/mainframe/modernize-mainframe-data-to-azure)

Archive a complete starting generation, then archive a delta containing one replacement balance per changed or new account. Obtain the expected **whole-ledger** count and total independently from the source owner after each cut. For the synthetic test data, the initial two balances total 12,333 cents. The next cut changes one balance, retains another and adds a third, for a total of 1,119 cents.

```sh
python transfer.py --account-url https://<account>.blob.core.windows.net --dataset FIN.LEDGER --generation G0001V00 load-ledger --expected-accounts 2 --expected-total-cents 12333
python transfer.py --account-url https://<account>.blob.core.windows.net --dataset FIN.LEDGER --generation G0002V00 load-ledger --previous G0001V00 --expected-accounts 3 --expected-total-cents 1119
```

Consumers read `mainframe-records/ledgers/FIN.LEDGER/current.json`. The balances and the source generation, digest and control totals commit in one conditional blob write. A failed reconciliation leaves the previous version readable. If two writers race or the response is lost, retry with the original inputs. A replay of the current generation returns its receipt. A stale predecessor fails before it can replace a newer balance.

This example keeps the keyed balance set in memory and supports consecutive `GnnnnV00` generations. Deletion records, generation wraparound, other copybooks, database CDC and large datasets need their own processing contract. Verify the copybook, control totals and a representative migration with the source owner before a production cutover.

## Local verification

Run `python -m unittest -v test_ledger` for the ledger integration tests. These start Azurite in a disposable Docker container. To use a local npm installation of Azurite instead, set `AZURITE_BLOB_JS` to its `dist/src/blob/main.js`. The tests exercise the initial load, incremental load, replay, stale inputs, a failed reconciliation and a concurrent writer using real Blob SDK requests.

Run `python -m unittest discover -v` from this directory with Docker running. The suite uses pinned Linux OpenSSH and Azurite images on loopback ports, generated keys and synthetic data. It verifies a byte-identical SFTP return, positive and negative packed amounts, conversion replay, restart between writing the content and manifest, rejection of the wrong SSH host key and preservation of an existing destination. Test containers are removed at completion. Run `terraform -chdir=terraform test` and `python bicep/tests/validate.py --bicep bicep` from the starter root to check the infrastructure. A mainframe owner must verify the source export, catalog attributes, encoding, reconciliation and restored application behavior on an entitled system.
