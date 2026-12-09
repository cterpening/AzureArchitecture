# Search document content and external metadata

The Blob indexer reads the document body, filename, URL and author from `metadata-documents`. A second indexer reads document type and business impact from `DocumentMetadata` in Table Storage. They write different fields into one document in `document-metadata-v1`. A reader can search text and apply metadata filters in a single request, then follow the returned excerpt to its source. This implements the Architecture Center's two-indexer design. [File content and metadata architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/search-blob-metadata)

Both indexers use the same URL-safe `base64Encode` mapping to produce the Search key. The Blob indexer takes `metadata_storage_path`. The Table indexer takes the identical, unencoded URI from `BlobUri`. The table's `PartitionKey` and `RowKey` are independent of the Search key. Use the exact canonical URL produced by the Blob indexer, including casing and escaping, when adding existing files. The sample uses simple filenames and inserts the Blob SDK's URL verbatim. Each table row must refer to one file and each file must have at most one metadata row. [Indexing Azure Tables](https://learn.microsoft.com/en-us/azure/search/search-how-to-index-azure-tables) · [Search field mappings](https://learn.microsoft.com/en-us/azure/search/search-indexer-field-mappings#base64encode-function)

| Source | Indexed fields |
| --- | --- |
| File body and Blob metadata | Content, filename, source URL and author |
| Table entity | Document type and business impact, joined by `BlobUri` |
| Query response | A matching excerpt or the opening passage, author, source URL, type and impact |

## Test locally

Use Python 3.12 in a virtual environment, Terraform 1.13.5, Bicep CLI 0.49.2 and a disposable Azurite instance running its Blob and Table endpoints. Run these commands from `ai-ml/ai-search-vector-rag`.

```bash
# Second terminal
azurite --blobHost 127.0.0.1 --queueHost 127.0.0.1 --tableHost 127.0.0.1 --location /tmp/file-metadata-azurite --skipApiVersionCheck --disableTelemetry
```

```bash
python -m pip install -r metadata/requirements.txt
METADATA_TEST_STORAGE='UseDevelopmentStorage=true' python -m unittest discover -s metadata/tests -v
python -m pip check
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
bicep build-params bicep/metadata-example.bicepparam --stdout
```

The test writes two real blobs and table entities to Azurite, reads their content and properties and exercises both indexing definitions through the production Search SDK. A loopback Search fixture applies the mapped fields. The tests check a Table-first run, subsequent merge, filtered source excerpts, a metadata-only update, repeated installation, conflicting seed data and failed indexer execution. Search's managed PDF/Office extraction, incremental change tracking, query ranking and Entra role propagation need an Azure service run. The local source data consists of synthetic text files.

## Provision and run

Use one infrastructure format. In Terraform, set `enable_metadata_search = true` with the starter's required `project_name`. For Bicep, set `enableMetadataSearch = true` and provide a unique name and suffix in a copy of the example parameter file. The optional resources include a private input container and a table in the same storage account. The Search service uses managed identity for reads and enables Entra authorization for operator and query clients. The baseline provisions its own billable OpenAI deployments even though keyword and metadata retrieval requires no model calls. [Terraform](../terraform/metadata.tf) · [Bicep inputs](../bicep/metadata-example.bicepparam) · [Starter foundation](../README.md)

After reviewing and applying the chosen foundation, export the workload settings. The Bicep example assumes the deployment name is supplied in `DEPLOYMENT` and the existing group in `GROUP`.

```bash
# Terraform
terraform -chdir=terraform output -json metadata_settings > metadata-settings.json

# Bicep
az deployment group show -g "$GROUP" -n "$DEPLOYMENT" --query properties.outputs.metadataSettings.value -o json > metadata-settings.json
```

Run `seed` with an identity allowed to write the sample Blob container and Table. The managed indexers need only read access to those sources. Run `install` and `sync` with Search Service Contributor access. Installation reserves its index, two data sources, and two indexers by name. A retry accepts previously installed definitions with the same configuration fingerprint and reports a collision with different definitions.

```bash
python metadata/documents.py --settings metadata-settings.json seed
python metadata/documents.py --settings metadata-settings.json install
python metadata/documents.py --settings metadata-settings.json sync
```

Each indexer also runs hourly. `sync` starts each one and checks for a completed execution newer than its last run. It returns a count for each successful run and fails on a failed item or timeout. Seed the two synthetic samples before the first installation to exercise the initial indexer runs. An operator can add further documents and Table rows following the mapping above.

Give readers Search Index Data Reader scoped to the `document-metadata-v1` index. Restrict the authoring roles to the people responsible for the corpus. The two inputs share an index, so authors with write access to the metadata table must be trusted to associate metadata with the correct files. File-level ACL enforcement, network isolation, live workspaces and reader principals are environment choices. The user’s access to an original source URL is evaluated by Blob Storage. [Index-scoped roles](https://learn.microsoft.com/en-us/azure/search/search-security-rbac#grant-access-to-a-single-index)

```bash
python metadata/documents.py --settings metadata-settings.json query harbor --impact high --type Report
```

The sample returns `handoff.txt` by Taylor with an excerpt that mentions the orange channel. The second file also mentions the harbor, but its type and impact differ. The query excludes partially indexed records until both sources contribute their required fields. Results can lag source changes until both indexers finish. Use actual group boundaries for access decisions because impact and type are ordinary search filters.

## Retention and operations

The two sources share a document key. A rename changes that key. Removing a blob or Table row alone does not reliably remove its previously joined fields from the index. For removals, stop or coordinate both indexers, remove the paired inputs, explicitly delete the corresponding Search document and confirm synchronization before resuming access. Rebuild a new index from authoritative sources when rekeying many documents. This starter leaves retention policy, custom enrichment skills, document-level access enforcement and production replica count to the target workload.

When cleaning up a dedicated environment, remove both indexers and data sources before removing their index and storage inputs. Search units, storage and the starter's other provisioned services can incur charges while idle. [Article reliability and cost guidance](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/search-blob-metadata#considerations)
