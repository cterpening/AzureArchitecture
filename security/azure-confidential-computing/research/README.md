# Controlled research export

This worked example adds private research and release accounts to the confidential-computing starter. Five Microsoft Entra principals receive separate container-level roles. The data owner loads a synthetic CSV. A researcher can read it and propose an aggregate. A reviewer can inspect the candidate and record an approval or denial. The publishing identity can read candidates and reviews and write released aggregates. Consumers can read only the release container. Both account endpoints require private connectivity and export Blob read, write and delete logs to your workspace. [Microsoft research architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/secure-compute-for-research)

## Deploy the profile

Provide the object from [profile.example.json](profile.example.json) as Terraform `research_export` or Bicep `researchExport`. Replace all sample IDs. The supplied Blob private DNS zone must be linked to the approved client networks. The confidential-computing subnet hosts the research endpoint. Use a separate release subnet for the publication endpoint. The deployment identity needs permissions for both subnets, the zone, audit workspace and scoped role assignments. The publisher needs private routes to both endpoints. The template returns both account names.

## Exercise a release

Install `python -m pip install -r requirements.txt`. Run each action using its corresponding identity through `DefaultAzureCredential`. The source CSV columns are `subject_id,name,outcome`. Each synthetic subject appears once. Allowed outcomes are `complete`, `partial` and `withdrawn`. The fixed release format contains only the total and three cell counts. Each nonempty cell needs at least five subjects. A real research owner must review the dataset, the aggregate definition and the risk from repeated releases before adopting a disclosure rule.

```sh
# Researcher
python export.py --research-url "$RESEARCH_URL" --study "$STUDY_UUID" propose --source entries.csv

# Reviewer, using the SHA-256 returned above
python export.py --research-url "$RESEARCH_URL" --study "$STUDY_UUID" inspect --digest "$DIGEST"
python export.py --research-url "$RESEARCH_URL" --study "$STUDY_UUID" review --digest "$DIGEST" --decision allow

# Publisher
python export.py --research-url "$RESEARCH_URL" --study "$STUDY_UUID" publish --digest "$DIGEST" --release-url "$RELEASE_URL"
```

A review binds one decision to one study and digest. A publisher rechecks the candidate bytes and schema before creating the release. Identical retries preserve the existing result. A missing or denied approval, a changed payload or unrecognized fields prevent release. Retain independent approval and access logs according to the project's retention policy.

## Verify locally

Run `python verify_access.py --bicep PATH_TO_BICEP` and the Terraform tests in both initialized starter variants. For the data-path test, provide `RESEARCH_AZURITE_URL` for a disposable loopback Azurite Blob service and its `RESEARCH_AZURITE_KEY`. Run `python test_export.py -v`. The fixture creates scoped SAS credentials and synthetic input. An attempted direct researcher write to the release container and publisher read of the source both return HTTP 403. The Azure deployment uses Microsoft Entra identities. Tenant RBAC propagation, private routing, desktop session restrictions and research-owner disclosure approval need live checks.
