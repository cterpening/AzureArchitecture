# Architecture — Azure Attestation

## Overview

Azure Attestation verifies the integrity of platform components and TEEs (SGX, TDX, TPM). This pattern deploys an attestation provider.

## Security Controls

- SGX/TDX quote verification
- TPM-based attestation
- JWT token issuance for verified trust
