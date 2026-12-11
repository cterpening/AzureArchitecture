"""Build a Fabric-importable PySpark notebook from the checked-in transformation."""
import argparse
import json
from pathlib import Path


def notebook():
    def code(source, tags=()):
        return {"cell_type": "code", "execution_count": None, "outputs": [],
                "metadata": {"tags": list(tags)}, "source": source.splitlines(keepends=True)}
    cells = [
        code('source = "Files/landing/orders-demo.jsonl"\nbatch = "demo-001"\n', ["parameters"]),
        code(Path(__file__).with_name("medallion.py").read_text(encoding="utf-8")),
        code("load_batch(spark, source, batch).show(truncate=False)\n"),
    ]
    return {"nbformat": 4, "nbformat_minor": 4, "metadata": {
        "kernelspec": {"display_name": "Synapse PySpark", "language": "python", "name": "synapse_pyspark"},
        "language_info": {"name": "python"},
    }, "cells": cells}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_text(json.dumps(notebook(), indent=2) + "\n", encoding="utf-8")
