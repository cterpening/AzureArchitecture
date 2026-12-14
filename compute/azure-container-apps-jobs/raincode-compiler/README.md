# Rehost a COBOL batch program with Raincode

This manual Azure Container Apps Job compiles and runs the existing [fixed-record ledger program](../../batch-processing-azure-batch/mainframe-batch/ledger.cob) with the Raincode COBOL compiler and runtime. The pilot checks full standard output, operating-system return code, input digest and source digest against separately approved source results. It covers ordinary credits/debits, empty input and an invalid transaction direction. The shell commands below assume the vendor's licensed Linux distribution and container-use grant. [Azure architecture](https://learn.microsoft.com/azure/architecture/reference-architectures/app-modernization/raincode-reference-architecture) · [Raincode compiler and runner](https://raincode.com/docs/Compiler-document/UserGuide/StackUserGuide.html)

1. On the reference host, compile the source in fixed-format mode and preserve the original job result for each test case in [pilot.py](pilot.py). The valid data returns two credits (825 minor units) and one debit (250 minor units). The invalid case returns 8. To generate a local rehearsal oracle with an installed GnuCOBOL compiler, use `python pilot.py reference reference.json --engine gnucobol`. Archive the baseline and identify its actual compiler and host. Replace rehearsal evidence with the approved source job outputs before product acceptance. The program reads line-sequential display data. Configure the vendor runtime's external file encoding for the fixture, including the line delimiter and decimal digit representation.
2. In this directory stage the reviewed baseline as `approved-reference.json` for the image build. Supply an existing private, digest-pinned Linux image with licensed `cobrc`, `rclrun`, Python 3 and a writable temporary directory. If the vendor license uses a server, authorize the job network and manage the license outside the image. Build using the repository root as context and push to your private registry. Fetch and record the resulting manifest digest. The Dockerfile copies the approved source and reference. The runner compiles with `cobrc`, finds the resulting DLL, executes it with `rclrun`, and returns a failing job on a difference.
3. Create or select a Container Apps environment and an Entra identity with pull access to the specified registry. Apply [Terraform](terraform/job.tf) or [Bicep](bicep/job.bicep) with the environment ID, registry host, its pull identity and digest-pinned image. Both define a manual, single-replica job. Start it in the pilot subscription with `az containerapp job start --name <job> --resource-group <group>`, inspect its execution status and console results, and preserve the successful comparison together with its source and image digests. [Container Apps jobs](https://learn.microsoft.com/azure/container-apps/jobs)
4. For workstation acceptance the same command used in the image is `python pilot.py verify approved-reference.json --source ledger.cob --engine raincode`. A source digest or output mismatch fails. Each execution compiles in a new directory. Set `COBRC` or `RCLRUN` to an explicit installed executable path if the binaries are outside PATH.

To check locally, install GnuCOBOL with `cobc` on PATH and run `python tests/verification.py`. It builds and runs the real COBOL source twice, checks return codes 0, 0 and 8 and rejects an incorrect return code. Run `terraform test` after initialization and `python tests/job.py` with Bicep on PATH to verify the native deployment options. The Raincode compiler, allowed distribution/activation, actual independently captured source outputs, and execution in the configured Azure environment remain licensed acceptance items.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.06 | $1.80 | $21.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
