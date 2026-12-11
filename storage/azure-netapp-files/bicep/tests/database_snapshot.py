"""Prepare temporary native or AVM entry points with the shared ANF database modules."""
from contextlib import contextmanager
from pathlib import Path
import shutil
import tempfile


BICEP = Path(__file__).resolve().parents[1]


@contextmanager
def entry_directory(variant):
    with tempfile.TemporaryDirectory() as scratch:
        root = Path(scratch)
        native = root / "bicep"
        native.mkdir()
        for source in BICEP.glob("*.bicep"):
            shutil.copy2(source, native)
        if variant == "AVM_Bicep":
            avm = root / variant
            avm.mkdir()
            shutil.copy2(BICEP.parent / variant / "main.bicep", avm)
        yield root / variant
