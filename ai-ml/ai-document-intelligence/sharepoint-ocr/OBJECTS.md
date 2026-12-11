# Index the words inside detected objects

The SharePoint flow sends the same PNG or JPEG to a published AI Builder object-detection model and the existing Azure Document Intelligence account's `prebuilt-read` model. An HTTP-triggered Azure Function intersects the two sets of coordinates, then Power Automate writes object-specific text and structured matches back to the original SharePoint file using its ETag. A diagram with a pump, a valve and a title outside both objects yields two searchable labels. [Microsoft reference workflow](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/ai/extract-object-text)

## Provision and connect

1. Train and publish an AI Builder object-detection model with representative labeled images. Record its model GUID. Prepare a Power Platform environment with AI Builder capacity, Dataverse, SharePoint, Azure Document Intelligence and HTTP actions allowed by DLP. Choose a connection identity for the **Azure Document Intelligence** connector and obtain its Entra **object ID**. [AI Builder detection inputs and outputs](https://learn.microsoft.com/en-us/ai-builder/object-detection-model-in-flow)
2. Deploy the starter in Terraform/AVM Terraform with `object_ocr = { document_reader_id = "<principal-object-guid>" }`, or Bicep/AVM Bicep with `objectOcr = { documentReaderId: '<principal-object-guid>' }`. This provisions a dedicated HTTPS Python Function host, its plan/storage and Cognitive Services User on the existing Document Intelligence account for the connection identity. The trained object detector stays in its Power Platform environment. Retrieve `document_intelligence_endpoint` and `object_match_url` from Terraform outputs, or `documentIntelligenceEndpoint` and `objectMatchUrl` from Bicep. Both can coexist with the starter's custom document-model timer.
3. From the [matcher](matcher/) directory publish the Function code with Azure Functions Core Tools using `func azure functionapp publish <deployed-site-name> --python`. Create a **function-specific** key for `match_objects`. Place the value in an authorized Azure Key Vault secret and register a Secret-type Power Platform environment variable referencing it. Keep only its schema name, such as `aao_MatchSecret`, in the package configuration. Rotate the key and Key Vault value together. The flow's secret retrieval and HTTP actions hide their inputs/outputs from run history. [Key Vault-backed environment variables and permissions](https://learn.microsoft.com/en-us/power-apps/maker/data-platform/environmentvariables-azure-key-vault-secrets)
4. Run [setup-library.ps1](setup-library.ps1) as described in the [SharePoint setup guide](README.md). This creates plain-text columns for searchable labels, structured object matches, status, reason and source version. Configure a Microsoft Entra-integrated Azure Document Intelligence connection with the **exact account endpoint returned by IaC**. The native `AnalyzeDocumentV40` action invokes `prebuilt-read` at API version `2024-11-30`. Ensure the connector can reach the account endpoint and the HTTP action can reach the Function under the chosen network policy. [Document Intelligence connector](https://learn.microsoft.com/en-us/connectors/formrecognizer/)
5. Inspect the trained detector's output on one known image. Choose `normalized` if the coordinates are fractions of the image dimensions, or `pixel` for true pixel coordinates. Match the same orientation and original file across both actions. Build the object workflow using the values above and bind all three connection references.

```powershell
python package.py --site $site --library $libraryGuid --object-model $detectionModelGuid --matcher-url $functionUrl --key-variable aao_MatchSecret --detector-units normalized --output ObjectText.zip
pac solution create-settings --solution-zip ObjectText.zip --settings-file connections.json
# Set aao_sharepoint, aao_aibuilder and aao_documentread to the authorized connection IDs.
pac solution import --path ObjectText.zip --settings-file connections.json
```

Check the flow designer, the trained model, the Document Intelligence connection endpoint and the matcher URL before enabling the flow. The object package and the whole-document package use the same solution/flow identity. Deploy one configuration per environment and library. Deploying the object configuration updates that flow. Plain JPEG/PNG works directly with the detector. A PDF requires page rasterization and a page-number/size mapping before passing a page image to a trained detector; the included SharePoint flow sends PDFs to review.

## Geometry and review

For each OCR page the matcher normalizes each word's full polygon using that page's reported width, height and unit. It normalizes detections against their source frame and keeps distinct objects even if their labels coincide. It accepts pixel, inch and normalized frames in its API. When detector and OCR units differ, supply the source detector raster dimensions for that page in `detectorPages`. The matcher rejects an unspecified scale. Document Intelligence's page angle describes the reading orientation. The matcher uses the returned quadrilaterals in original-page coordinates.

The Function tests real polygon intersection. A word touching only an edge or lying in the empty corner of a rotated word's axis-aligned bounds is excluded. If multiple objects intersect a word, the largest area wins. A tie goes to review. Within each object, words follow OCR span order. Independent pages cannot intersect. The flow stores:

- `OCRText` as one line per matched object, for example `pump: PUMP P47`.
- `OCRMatches` as a JSON array containing object ID within the response, label, confidence when supplied, page, normalized coordinates and matched text.
- `NeedsReview` for no matches, ambiguous geometry, unsupported uploads or values that exceed the column limit. An unavailable connector, stale analysis or failed Function call is recorded for retry, subject to the item's ETag.

## Verify the object path

Create a representative diagram matching your trained model with two labeled objects and an outside heading. Supply the live helper with an expected manifest such as:

```json
{"matches":[{"label":"pump","text":"P47"},{"label":"valve","text":"V82"}],"exclude":["OUTSIDE S99"]}
```

Run `verify-live.ps1` with the readable and blank files, `-ExpectedText P47` and `-ObjectsManifest expected.json`. It checks the hosted connector, Function and original library columns. Then follow the Microsoft 365 crawl/search verification in [README.md](README.md). Licensed model quality, tenant connections, search schema and crawl latency require the target tenant.

Locally install Pillow and [matcher/requirements.txt](matcher/requirements.txt), build the OCR fixture image from `tests/Dockerfile`, and run the following:

```sh
python tests/test_objects.py --ocr-image ocr-drill:local
python tests/test_flow.py --ocr-image ocr-drill:local
python tests/test_package.py --pac pac
python tests/test_infrastructure.py --bicep bicep
```

The object drill reads the packaged flow graph and sends its actual request through loopback HTTP to the Function entry point. A labeled fixture supplies object detections, and Tesseract reads real words/pixel polygons from the test diagram in the Document Intelligence response format. It verifies disjoint objects, omitted outside text, rotated polygons, inch/pixel conversion, missing dimensions, two pages, overlapping labels and replay. The Power Platform CLI round-trips both package configurations and resolves their connection references.
