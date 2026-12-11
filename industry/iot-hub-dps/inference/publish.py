"""Generate one of two small example ONNX image classifiers or publish a compatible production artifact."""
import argparse
import hashlib
import json
from pathlib import Path

from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.storage.blob import ContainerClient
import numpy as np
from onnx import TensorProto, checker, helper, numpy_helper

from state import MAX_MODEL, session


def demo(version):
    # White pixels around the center indicate a synthetic surface defect. V2 also inspects the outer columns.
    weights = np.zeros((8, 8), dtype=np.float32)
    if version == "v1":
        weights[2:6, 2:6] = 1
    elif version == "v2":
        weights[2:6, :] = 1
    else:
        raise ValueError("Choose v1 or v2 for the example classifier")
    graph = helper.make_graph([
        helper.make_node("MatMul", ["pixels", "weights"], ["hot"]),
        helper.make_node("Add", ["hot", "bias"], ["logit"]),
        helper.make_node("Sigmoid", ["logit"], ["defect_probability"])], "surface-inspection",
        [helper.make_tensor_value_info("pixels", TensorProto.FLOAT, [1, 64])],
        [helper.make_tensor_value_info("defect_probability", TensorProto.FLOAT, [1, 1])],
        [numpy_helper.from_array(weights.reshape(64, 1), "weights"),
         numpy_helper.from_array(np.array([-3.5], dtype=np.float32), "bias")])
    model = helper.make_model(graph, opset_imports=[helper.make_opsetid("", 17)], ir_version=8)
    checker.check_model(model)
    return model.SerializeToString()


def publish(container, version, data):
    if not 0 < len(data) <= MAX_MODEL:
        raise ValueError("Model size exceeds limit")
    session(data)
    digest = hashlib.sha256(data).hexdigest()
    blob = container.get_blob_client(digest + ".onnx")
    try:
        blob.upload_blob(data, overwrite=False)
    except ResourceExistsError:
        if hashlib.sha256(blob.download_blob().readall()).hexdigest() != digest:
            raise ValueError("Existing model artifact failed content-address verification")
    return {"version": version, "sha256": digest}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--account-url", required=True)
    cli.add_argument("--version", required=True)
    source = cli.add_mutually_exclusive_group(required=True)
    source.add_argument("--demo", choices=["v1", "v2"])
    source.add_argument("--file", type=Path)
    args = cli.parse_args()
    data = demo(args.demo) if args.demo else args.file.read_bytes()
    with DefaultAzureCredential() as cred, ContainerClient(args.account_url, "edge-models", credential=cred) as container:
        print(json.dumps(publish(container, args.version, data)))


if __name__ == "__main__":
    main()
