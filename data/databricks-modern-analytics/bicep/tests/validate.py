"""Check the databricks-modern-analytics registration entry point and optional source infrastructure."""
import argparse
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / "databricks-delta-lake" / "taxi-stream"))
from verify_template import verify

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep, ROOT, shipment_mlops=False)
