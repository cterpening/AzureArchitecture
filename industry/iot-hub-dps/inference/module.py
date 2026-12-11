"""Azure IoT Edge module for desired ONNX artifact updates, disconnected inference and feedback."""
import asyncio
import json
import logging
import os

from azure.core import MatchConditions
from azure.identity import DefaultAzureCredential
from azure.iot.device import Message
from azure.iot.device.aio import IoTHubModuleClient
from azure.storage.blob import ContainerClient

from state import EdgeState, MAX_MODEL


def fetch(container, desired):
    # The container endpoint and identity are supplied by the deployment. Twin patches select a content-addressed blob.
    digest = desired["sha256"]
    if len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
        raise ValueError("Expected a lowercase SHA-256 digest")
    artifact = container.get_blob_client(digest + ".onnx")
    props = artifact.get_blob_properties()
    if not 0 < props.size <= MAX_MODEL:
        raise ValueError("Model size exceeds limit")
    return artifact.download_blob(offset=0, length=props.size, etag=props.etag,
                                  match_condition=MatchConditions.IfNotModified).readall()


async def models(client, state, container, changed):
    while True:
        changed.clear()
        try:
            desired = (await client.get_twin())["desired"]
            revision = desired["$version"]
            if revision > state.current()[0] and desired.get("model"):
                model = desired["model"]
                artifact = await asyncio.to_thread(fetch, container, model)
                state.activate(revision, model, artifact)
            revision, version, digest = state.current()
            await client.patch_twin_reported_properties({"activeModel": {"desiredVersion": revision, "version": version, "sha256": digest}})
        except Exception:
            logging.exception("Model sync failed; retrying with the last verified model active")
        try:
            await asyncio.wait_for(changed.wait(), timeout=60)
        except TimeoutError:
            pass


async def infer(state):
    while True:
        if not state.classify_one():
            await asyncio.sleep(.2)
        else:
            await asyncio.sleep(0)


async def emit(client, state):
    while True:
        row = state.pending()
        if not row:
            await asyncio.sleep(.2)
            continue
        frame_id, body = row
        message = Message(body, content_encoding="utf-8", content_type="application/json")
        message.message_id = json.loads(body)["eventId"]
        try:
            await client.send_message_to_output(message, "predictions")
            state.acknowledge(frame_id)
        except Exception:
            logging.exception("Prediction remains pending after send failure")
            await asyncio.sleep(5)


async def run():
    state = EdgeState(os.environ.get("STATE_DB", "/state/inference.sqlite"), os.environ["IOTEDGE_DEVICEID"])
    client = IoTHubModuleClient.create_from_edge_environment()
    changed = asyncio.Event()

    async def receive(message):
        if message.input_name == "frames":
            try:
                state.enqueue(json.loads(message.data))
            except (ValueError, KeyError, TypeError, OSError) as exc:
                logging.warning("Rejected camera frame: %s", exc)

    async def changed_model(_patch):
        changed.set()

    client.on_message_received = receive
    client.on_twin_desired_properties_patch_received = changed_model
    try:
        with DefaultAzureCredential() as credential, ContainerClient(
                os.environ["MODEL_ACCOUNT_URL"], "edge-models", credential=credential) as container:
            await client.connect()
            await asyncio.gather(models(client, state, container, changed), infer(state), emit(client, state))
    finally:
        await client.shutdown()
        state.close()


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    asyncio.run(run())
