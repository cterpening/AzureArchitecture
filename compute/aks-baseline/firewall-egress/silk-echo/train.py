"""Fit a small stockout classifier to labeled synthetic examples and export standard ONNX."""
from pathlib import Path
import sys

import numpy as np
import onnx
from onnx import TensorProto, helper, numpy_helper


def train(path):
    # Features are current stock (hundreds) and historical daily demand (tens).
    x = np.array([[stock / 100, demand / 10] for stock in range(5, 106, 5) for demand in range(1, 16)], dtype=np.float32)
    y = np.array([stock < 7 * demand for stock in range(5, 106, 5) for demand in range(1, 16)], dtype=np.float32)[:, None]
    weights = np.zeros((2, 1), dtype=np.float32)
    bias = np.zeros(1, dtype=np.float32)
    for _ in range(1800):
        error = 1 / (1 + np.exp(-(x @ weights + bias))) - y
        weights -= 0.6 * (x.T @ error) / len(x)
        bias -= 0.6 * error.mean(axis=0)
    graph = helper.make_graph([helper.make_node("Gemm", ["features", "weights", "bias"], ["logits"]),
                               helper.make_node("Sigmoid", ["logits"], ["probability"])], "pilot-stockout",
                              [helper.make_tensor_value_info("features", TensorProto.FLOAT, [None, 2])],
                              [helper.make_tensor_value_info("probability", TensorProto.FLOAT, [None, 1])],
                              [numpy_helper.from_array(weights, "weights"), numpy_helper.from_array(bias, "bias")])
    model = helper.make_model(graph, opset_imports=[helper.make_operatorsetid("", 13)], ir_version=8)
    onnx.checker.check_model(model)
    onnx.save(model, Path(path))


if __name__ == "__main__":
    train(sys.argv[1])
