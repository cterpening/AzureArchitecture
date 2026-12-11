"""Send completed JPEG/PNG captures from a mounted camera spool to the edge frames output."""
import asyncio
import base64
from datetime import datetime, timezone
import json
import logging
from pathlib import Path
import sqlite3

from azure.iot.device import Message
from azure.iot.device.aio import IoTHubModuleClient


def capture(path):
    stat = path.stat()
    if stat.st_size > 150 * 1024:
        raise ValueError("Use an image under 150 KiB for the IoT message size limit")
    return {"frameId": path.name, "capturedAt": datetime.fromtimestamp(stat.st_mtime, timezone.utc).isoformat(),
            "imageBase64": base64.b64encode(path.read_bytes()).decode()}


async def run():
    client = IoTHubModuleClient.create_from_edge_environment()
    state = sqlite3.connect("/state/camera.sqlite")
    state.execute("create table if not exists submitted(id text primary key)")
    try:
        await client.connect()
        while True:
            for file in sorted(Path("/frames").iterdir()):
                if file.suffix.lower() not in {".png", ".jpg", ".jpeg"}:
                    continue
                if state.execute("select 1 from submitted where id=?", (file.name,)).fetchone():
                    continue
                try:
                    image = capture(file)
                except (OSError, ValueError) as exc:
                    logging.warning("Skipped camera capture %s: %s", file.name, exc)
                    continue
                message = Message(json.dumps(image), content_encoding="utf-8", content_type="application/json")
                message.message_id = image["frameId"]
                await client.send_message_to_output(message, "frames")
                with state:
                    state.execute("insert or ignore into submitted values(?)", (file.name,))
            await asyncio.sleep(2)
    finally:
        await client.shutdown()
        state.close()


if __name__ == "__main__":
    asyncio.run(run())
