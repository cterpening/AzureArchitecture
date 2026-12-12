# Index text from images in SharePoint

This Power Automate solution processes new files in a designated SharePoint document library. It calls AI Builder's prebuilt **Recognize text in an image or a PDF document** action and saves plain text, status and the source version on the original file. Supported JPEG, PNG and PDF uploads enter the OCR branch. Unreadable or oversized output goes to human review. [Architecture article](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/ai/extract-object-text) · [AI Builder OCR connector](https://learn.microsoft.com/en-us/ai-builder/flow-text-recognition)

For the reference architecture's object-specific extraction, start with the [object detection and coordinate-matching deployment](OBJECTS.md).

## Import and bind

1. Choose a Power Platform environment with Dataverse, AI Builder capacity and a flow owner licensed for the connectors. Provide supported SharePoint Online and Microsoft Dataverse connections. Check environment DLP rules allow the two connectors together and grant the flow's SharePoint identity read/edit access to the target library. Use a library with versioning enabled and allow its content to be crawled by search.
2. Use [PnP.PowerShell](https://pnp.github.io/powershell/) under an approved Entra application registration with delegated SharePoint permissions. Run the script as a library owner to create or check the four columns. The plain multiline `OCRText` column supports long text. Make a library view filtered to `OCRStatus = NeedsReview`. Reviewers can correct the recognized text and set the status to `Reviewed`.
3. Build a ZIP for this specific site URL and document library list GUID. The managed connections are bound at import. The package contains the cloud flow definition and two connection references. It contains no tenant tokens or connection secrets.

```powershell
./setup-library.ps1 -Site $site -Library $libraryGuid -ClientId $clientId
python package.py --site $site --library $libraryGuid --output ImageText.zip
pac solution create-settings --solution-zip ImageText.zip --settings-file connections.json
```

In `connections.json` enter the actual environment connection IDs for `aao_sharepoint` and `aao_aibuilder`. Use an authenticated Power Platform CLI profile for the target environment. Import using `pac solution import --path ImageText.zip --settings-file connections.json`, or use **Solutions → Import** and select the corresponding connections. Review the configured site and library in the flow designer and turn the flow on. The trigger polls for newly created files every three minutes. Existing files can be copied to the intake library or processed with an authorized backfill workflow. [Solution import](https://learn.microsoft.com/en-us/power-platform/alm/import-update-export-solutions) · [Microsoft's object-extraction example](https://github.com/microsoft/ExtractTextFromObjects)

4. Once representative files have been indexed, map the crawled property for the library's recognized-text column to a searchable managed property in the tenant's SharePoint search schema as appropriate for your library. Request library reindexing, wait for the crawl and search for a distinctive phrase inside an image. Confirm that a permitted user can retrieve the original file and that normal SharePoint library permissions govern results. Index propagation time depends on Microsoft 365, and local column values can be checked immediately after the flow completes. [SharePoint search schema](https://learn.microsoft.com/en-us/sharepoint/manage-search-schema)

## Review and replay

| Status | Library behavior |
| --- | --- |
| `Indexed` | Saves trimmed text in page and line order when 1–60,000 characters are available. |
| `NeedsReview` | Records the reason for blank OCR, unsupported files or content too long to fit the index column. The reviewer inspects the source. |
| `Retry` | Records an unavailable AI Builder or file-content action. Inspect run history and resubmit after service recovery. |
| `Reviewed` | Protects the reviewer's correction against a repeated run. |

The flow uses the list item's ETag for every metadata update. A concurrent content or metadata edit makes the conditional update fail, preserving the later version. Inspect the current item before resubmitting that run. Resubmission skips `Indexed`, `NeedsReview` and `Reviewed` items. An operator can deliberately set `Retry` and resubmit after checking the file. The create-only trigger avoids processing the flow's own metadata edits.

## Verify

For an authorized tenant drill, supply a legible image with a known phrase and a blank image. The script uploads two uniquely named source files and waits for their SharePoint results; it leaves both as evidence.

```powershell
./verify-live.ps1 -Site $site -Library $libraryGuid -ClientId $clientId -ReadableImage ./label.png -BlankImage ./blank.png -ExpectedText 'TRANSISTOR Q47'
```

For local checks, use Python 3.11+, Pillow, Docker and Microsoft Power Platform CLI. The connector fixture executes the packaged flow's decision graph and uses Tesseract to read actual PNG pixels. It exercises duplicate runs, an edit during recognition, technical failure and successful recovery. The CLI check unpacks and repacks the solution, compares the preserved workflow and resolves its two connection references. Hosted AI Builder accuracy, tenant import/activation, permissions and Microsoft 365 search propagation require the tenant drill.

```sh
python -m pip install Pillow
docker build -t ocr-drill:local tests
python tests/test_flow.py --ocr-image ocr-drill:local
python tests/test_package.py --pac pac
```

For full-page OCR use this configuration. To index only the words inside detected shapes, deploy the [object detector, Document Intelligence and Azure Function workflow](OBJECTS.md). The starter also provides an independent custom document-model workflow.
