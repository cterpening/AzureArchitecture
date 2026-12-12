ARG RAINCODE_BASE
FROM ${RAINCODE_BASE}
WORKDIR /pilot
COPY compute/azure-container-apps-jobs/raincode-compiler/pilot.py /pilot/pilot.py
COPY compute/batch-processing-azure-batch/mainframe-batch/ledger.cob /pilot/ledger.cob
COPY compute/azure-container-apps-jobs/raincode-compiler/approved-reference.json /pilot/reference.json
CMD ["python3", "/pilot/pilot.py", "verify", "/pilot/reference.json", "--source", "/pilot/ledger.cob", "--engine", "raincode"]
