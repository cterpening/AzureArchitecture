"""Use actual Blob, ONNX Runtime and IoT SDK MQTT/TLS delivery through a disposable local broker."""
import argparse
import asyncio
import base64
from contextlib import ExitStack, contextmanager, suppress
from datetime import datetime, timedelta, timezone
import hashlib
import json
from pathlib import Path
from queue import Queue
import ssl
import subprocess
import tempfile
import threading
import time
from urllib.parse import unquote
from uuid import uuid4

from azure.core.exceptions import ResourceExistsError
from azure.iot.device.aio import IoTHubModuleClient
from azure.storage.blob import ContainerClient
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
import numpy as np
import paho.mqtt.client as mqtt
from PIL import Image

from camera import capture
from deployment import render
from module import emit, fetch
from publish import demo, publish
from state import EdgeState


@contextmanager
def local_broker(folder):
    # The Azure IoT SDK uses the standard MQTT/TLS port for a gateway host.
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    now = datetime.now(timezone.utc)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "localhost")])
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
            .serial_number(x509.random_serial_number()).not_valid_before(now - timedelta(minutes=1))
            .not_valid_after(now + timedelta(days=1)).add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost")]), False)
            .add_extension(x509.BasicConstraints(ca=True, path_length=None), True).sign(key, hashes.SHA256()))
    (folder / "test.crt").write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    (folder / "test.key").write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                                        serialization.NoEncryption()))
    (folder / "test.conf").write_text("listener 8883\nallow_anonymous true\ncertfile /test/test.crt\nkeyfile /test/test.key\n")
    container = "edge-inference-" + uuid4().hex[:10]
    subprocess.run(["docker", "run", "--rm", "-d", "--name", container, "-p", "127.0.0.1:8883:8883",
                    "--mount", f"type=bind,source={folder},target=/test,readonly", "eclipse-mosquitto:2",
                    "mosquitto", "-c", "/test/test.conf"], check=True)
    observer = mqtt.Client()
    observer.tls_set(ca_certs=str(folder / "test.crt"), tls_version=ssl.PROTOCOL_TLS_CLIENT)
    queue = Queue()
    subscribed = threading.Event()
    observer.on_subscribe = lambda *args: subscribed.set()
    observer.on_message = lambda _c, _u, m: queue.put((m.topic, json.loads(m.payload)))
    try:
        for attempt in range(60):
            try:
                observer.connect("localhost", 8883)
                break
            except OSError:
                if attempt == 59:
                    raise
                time.sleep(.2)
        observer.loop_start()
        observer.subscribe("devices/+/modules/+/messages/events/#", qos=1)
        assert subscribed.wait(10)
        yield (folder / "test.crt").read_text(), queue
    finally:
        observer.disconnect()
        observer.loop_stop()
        subprocess.run(["docker", "stop", container], check=True, stdout=subprocess.DEVNULL)


async def drain(state, cert, queue):
    key = base64.b64encode(b"local-emulator-key").decode()
    connection = f"HostName=fixture.azure-devices.net;GatewayHostName=localhost;DeviceId=press;ModuleId=inference;SharedAccessKey={key}"
    client = IoTHubModuleClient.create_from_connection_string(connection,
                    server_verification_cert=cert, ensure_desired_properties=False, connection_retry=False)
    await client.connect()
    task = asyncio.create_task(emit(client, state))
    try:
        delivered = [await asyncio.to_thread(queue.get, True, 15) for _ in range(3)]
        for _ in range(50):
            if not state.pending():
                break
            await asyncio.sleep(.1)
        assert not state.pending()
        assert all(topic.startswith("devices/press/modules/inference/messages/events/") and "$.on=predictions" in unquote(topic)
                   for topic, _ in delivered)
        rows = [body for _, body in delivered]
        assert [(r["modelVersion"], r["classification"]) for r in rows] == [("v1", "normal"), ("v1", "normal"), ("v2", "defect")]
        assert len({r["eventId"] for r in rows}) == 3
        return rows
    finally:
        task.cancel()
        with suppress(asyncio.CancelledError):
            await task
        await client.shutdown()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--azurite-connection", required=True, help="Connection to disposable local Azurite Blob service")
    args = parser.parse_args()
    # Generate a unique test container for each run in the local emulator.
    with ContainerClient.from_connection_string(args.azurite_connection, "edge" + uuid4().hex) as container:
        container.create_container()
        try:
            v1 = publish(container, "v1", demo("v1"))
            v2 = publish(container, "v2", demo("v2"))
            assert publish(container, "v1", demo("v1")) == v1
            graph = render("registry.example/test@sha256:" + "1" * 64, "stmodels", v1, None)["modulesContent"]
            assert graph["inference"]["properties.desired"]["model"] == v1
            assert graph["$edgeHub"]["properties.desired"]["routes"]["feedback"].endswith("INTO $upstream")
            with tempfile.TemporaryDirectory() as temp, ExitStack() as cleanup:
                folder = Path(temp)
                db = folder / "state.sqlite"
                state = EdgeState(db, "press")
                cleanup.callback(state.close)
                pattern = np.zeros([8, 8], dtype=np.uint8)
                pattern[2:6, 0:2] = 255
                for name in ["first.png", "offline.png", "second.png"]:
                    Image.fromarray(pattern).save(folder / name)
                first, second = [capture(folder / name) for name in ["first.png", "second.png"]]
                state.enqueue(first)
                assert not state.classify_one()
                state.activate(1, v1, fetch(container, v1))
                assert state.classify_one()
                state.close()
                # The host starts again without a cloud fetch and retains v1 and its pending result.
                state = EdgeState(db, "press")
                cleanup.callback(state.close)
                assert state.current()[1:] == ("v1", v1["sha256"])
                try:
                    state.activate(2, v2, demo("v1"))
                except ValueError:
                    pass
                else:
                    raise AssertionError("Accepted a mismatched artifact")
                assert state.current()[1] == "v1"
                state.enqueue(first)
                assert not state.classify_one()
                state.enqueue(capture(folder / "offline.png"))
                assert state.classify_one()
                state.activate(3, v2, fetch(container, v2))
                assert not state.activate(2, v1, demo("v1"))
                state.enqueue(second)
                assert state.classify_one()
                state.close()
                state = EdgeState(db, "press")
                cleanup.callback(state.close)
                broker_files = folder / "tls"
                broker_files.mkdir()
                with local_broker(broker_files) as (cert, queue):
                    rows = asyncio.run(drain(state, cert, queue))
                assert [r["modelSha256"] for r in rows] == [v1["sha256"], v1["sha256"], v2["sha256"]]
                state.enqueue(second)
                assert not state.classify_one() and not state.pending()
                state.close()
                print("Three images classified across an ONNX revision and offline restart. Azure IoT SDK delivered three buffered predictions.")
        finally:
            container.delete_container()


if __name__ == "__main__":
    main()
