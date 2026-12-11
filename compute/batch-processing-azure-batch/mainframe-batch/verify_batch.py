"""Compare compiled COBOL with the replacement after a worker exit using actual Azure Blob requests."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import uuid

from azure.core.exceptions import ServiceRequestError
from azure.storage.blob import BlobServiceClient
from reconcile import WIDTH, reconcile


def verify():
    service = BlobServiceClient.from_connection_string(os.environ["BLOB_TEST_CONNECTION"], api_version="2023-11-03",
                                                        retry_total=0)
    name = "test" + uuid.uuid4().hex
    container = service.get_container_client(name)
    for attempt in range(30):
        try:
            container.create_container()
            break
        except ServiceRequestError:
            if attempt == 29:
                raise
            time.sleep(1)
    source, control = container.get_blob_client("day.fb"), container.get_blob_client("day.json")
    rows = ["A0000001C000000105", "A0000002D000000008", "A0000001D000000022",
            "A0000003C000000000", "A0000004C999999999", "A0000002D000000010"]
    payload = "".join(rows).encode("cp037")
    source.upload_blob(payload)
    try:
        with tempfile.TemporaryDirectory() as scratch:
            cwd = Path(scratch)
            # Host GnuCOBOL reads the same DISPLAY fields after fixed-block IBM-037 transcoding.
            (cwd / "ledger.display").write_text("".join(
                payload[i:i + WIDTH].decode("cp037") + "\n" for i in range(0, len(payload), WIDTH)), encoding="ascii")
            subprocess.run(["cobc", "-x", "-o", str(cwd / "reference"), str(Path(__file__).with_name("ledger.cob"))], check=True)
            output = subprocess.check_output([str(cwd / "reference")], cwd=cwd, text=True)
            expected = tuple(int(value) for value in output.strip().split(","))
        assert expected == (3, 3, 1000000104, 40)
        worker = subprocess.run([sys.executable, __file__, "--interrupt", name])
        assert worker.returncode == 35 and b'"next_record":2' in control.download_blob().readall()
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lambda _: reconcile(source, control, chunk_records=2), range(2)))
        assert results[0] == results[1] == reconcile(source, control)
        result = results[0]
        assert result["complete"] and result["next_record"] == len(rows) and result["net_cents"] == expected[2] - expected[3]
        assert tuple(result[k] for k in ("credit_count", "debit_count", "credit_cents", "debit_cents")) == expected
        source.upload_blob(payload + rows[0].encode("cp037"), overwrite=True)
        try:
            reconcile(source, control)
            raise AssertionError("Replacement input used a prior control.")
        except ValueError as exc:
            assert "different source" in str(exc)
        bad = container.get_blob_client("bad.fb")
        bad.upload_blob((rows[0] + "A0000001X000000003").encode("cp037"))
        bad_control = container.get_blob_client("bad.json")
        try:
            reconcile(bad, bad_control, chunk_records=2)
            raise AssertionError("A malformed transfer committed.")
        except ValueError as exc:
            assert "record 2" in str(exc) and not bad_control.exists()
        print(f"COBOL and the restarted Blob worker matched {len(rows)} records and {result['net_cents']} net cents.")
    finally:
        container.delete_container()


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--interrupt":
        service = BlobServiceClient.from_connection_string(os.environ["BLOB_TEST_CONNECTION"], api_version="2023-11-03")
        container = service.get_container_client(sys.argv[2])
        reconcile(container.get_blob_client("day.fb"), container.get_blob_client("day.json"), 2,
                  after_commit=lambda _: os._exit(35))
    else:
        verify()
