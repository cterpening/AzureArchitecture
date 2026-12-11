# Verify custody of a supplied disk image

The collector copies a supplied file into a private Blob container, verifies the uploaded bytes, and signs a numbered receipt. A holder can offer custody to one named custodian. That custodian signs an acceptance. Each receipt names the case, image SHA-256, custodian, claimed UTC time and previous receipt digest. The verifier reads and hashes the image independently and checks each signature against a trusted public-key roster. [Azure forensic architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/forensics)

## Prepare the evidence container

Set the optional `custody` input on the Terraform or Bicep starter. Supply the retention period in days and distinct existing Microsoft Entra object IDs for the collecting group and the read-only verification group. Terraform uses `retention_days`, `writer_principal_id` and `reader_principal_id`. Bicep uses `retentionDays`, `writerPrincipalId` and `readerPrincipalId`. Each group receives its Blob data role only on `evidence-custody`. Use a host with approved network access to the account, and keep Terraform monitoring enabled for Blob read, write and delete logs.

The template creates a container-level retention policy. For a real case, the evidence owner first tests a synthetic image and reviews the account, group membership and interval. Locking the policy permanently limits subsequent policy changes to retention extensions. Retrieve the current ETag with `az storage container immutability-policy show`, lock the reviewed policy with its exact ETag, and retain the resulting policy state and effective dates with the case. For subsequent infrastructure changes, plan around the existing locked policy and retain the evidence account for its full lifecycle. [Container retention behavior](https://learn.microsoft.com/en-us/azure/storage/blobs/immutable-container-level-worm-policies) · [Azure CLI policy commands](https://learn.microsoft.com/en-us/cli/azure/storage/container/immutability-policy)

## Collect and transfer

Use Python 3.11 or newer and install `python -m pip install -r requirements.txt`. Each custodian creates their own Ed25519 signing key in access-controlled storage and shares the public key with the independent verifier. The local example accepts unencrypted private PEM files. Restrict filesystem permissions and locate temporary storage on an encrypted volume with space for one copy of the source. The production procedure also needs a trusted clock and a custodian-approved public-key roster.

```sh
openssl genpkey -algorithm ED25519 -out alice.private.pem
openssl pkey -in alice.private.pem -pubout -out alice.public.pem
```

Use a roster such as `{"alice":"alice.public.pem","bob":"bob.public.pem"}`. Keep each private key with its owner. On an authorized host, use the Blob URL of the account and independently record the SHA-256 of the original file. Preserve each committed head outside the container so a verifier can detect a missing tail. A retried identical transition returns its original receipt digest. After competing offers, read the winning receipt before retrying.

```sh
ACCOUNT=https://ACCOUNT.blob.core.windows.net
IMAGE_SHA=$(sha256sum synthetic.img | cut -d' ' -f1)
HEAD1=$(python receipts.py --account-url "$ACCOUNT" --case sample --roster roster.json collect --actor alice --key alice.private.pem --source synthetic.img)
HEAD2=$(python receipts.py --account-url "$ACCOUNT" --case sample --roster roster.json offer --actor alice --key alice.private.pem --previous "$HEAD1" --recipient bob)
```

Bob verifies the offered head and original digest received independently, then accepts it on his own host. The collecting and receiving custodians need Blob write access. The independent verifier needs only read access.

```sh
python receipts.py --account-url "$ACCOUNT" --case sample --roster roster.json verify --head "$HEAD2" --image-digest "$IMAGE_SHA"
HEAD3=$(python receipts.py --account-url "$ACCOUNT" --case sample --roster roster.json accept --actor bob --key bob.private.pem --previous "$HEAD2")
python receipts.py --account-url "$ACCOUNT" --case sample --roster roster.json verify --head "$HEAD3" --image-digest "$IMAGE_SHA"
```

## Reproduce the local checks

Run `python verify_template.py --bicep PATH_TO_BICEP` for both Bicep variants, and `terraform test` from each initialized Terraform entry point. Run `python test_receipts.py -v` against a disposable Azurite Blob service with `CUSTODY_AZURITE_URL` set to its loopback account URL and `CUSTODY_AZURITE_KEY` to its emulator key. Each test creates and removes its own random container. Tests use a synthetic two-MiB file, a separate digest implementation, competing offers, altered bytes and signatures, and a removed receipt. Azure retention locking, real role enforcement and an actual signed case handoff require the evidence owner's environment.
