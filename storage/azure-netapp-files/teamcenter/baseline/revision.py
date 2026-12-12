"""Compare a controlled Teamcenter revise operation with an independent Active Workspace export."""
import argparse
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET


NS = "{http://www.plmxml.org/Schemas/PLMXMLSchema}"


def identity(node):
    refs = [x for x in node.findall(NS + "ApplicationRef") if x.get("application", "").casefold() == "teamcenter"]
    if len(refs) != 1 or not refs[0].get("label"):
        raise ValueError("Require one Teamcenter ApplicationRef label per selected object.")
    return {"label": refs[0].get("label"), "version": refs[0].get("version")}


def export(path, item, revision):
    if not 0 < path.stat().st_size <= 32 * 1024 * 1024:
        raise ValueError("Use a bounded, item-specific PLM XML export.")
    raw = path.read_bytes()
    if b"<!doctype" in raw.replace(b"\x00", b"").lower():
        raise ValueError("Use PLM XML without DTD declarations.")
    tree = ET.fromstring(raw)
    if tree.tag != NS + "PLMXML":
        raise ValueError("The export must use the Siemens PLM XML namespace.")
    ids = [n.get("id") for n in tree.iter() if n.get("id")]
    if len(ids) != len(set(ids)):
        raise ValueError("Duplicate XML object identifiers.")
    products = [p for p in tree.iter(NS + "Product") if p.get("productId") == item]
    if len(products) != 1 or not products[0].get("id"):
        raise ValueError("Require exactly one matching product ID.")
    product = products[0]
    candidates = [r for r in tree.iter(NS + "ProductRevision")
                  if r.get("revision") == revision and r.get("masterRef") == "#" + product.get("id")]
    if len(candidates) != 1:
        raise ValueError("The requested revision must refer to the selected product in this export.")
    return {"item": item, "revision": revision, "product_ref": identity(product), "revision_ref": identity(candidates[0]),
            "xml_sha256": hashlib.sha256(raw).hexdigest()}


def verify(before, saved, independent):
    if not (before["item"] == saved["item"] == independent["item"] and
            before["product_ref"]["label"] == saved["product_ref"]["label"] == independent["product_ref"]["label"]):
        raise ValueError("All three exports must refer to the same Teamcenter product.")
    if before["revision"] == saved["revision"] or before["revision_ref"] == saved["revision_ref"]:
        raise ValueError("Revise must create a distinct revision object for the original product.")
    if independent["revision"] != saved["revision"] or independent["revision_ref"] != saved["revision_ref"]:
        raise ValueError("The independent export must resolve the persisted revision object.")
    if independent["xml_sha256"] == saved["xml_sha256"]:
        raise ValueError("Supply separate exports with distinguishable export metadata or document-local IDs.")
    return {"item": saved["item"], "before": before, "saved": saved, "independent": independent}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("before", "saved", "independent", "receipt"):
        p.add_argument("--" + name, type=Path, required=True)
    for name in ("item", "old-revision", "new-revision"):
        p.add_argument("--" + name, required=True)
    a = p.parse_args()
    result = verify(export(a.before, a.item, a.old_revision), export(a.saved, a.item, a.new_revision),
                    export(a.independent, a.item, a.new_revision))
    with a.receipt.open("x", encoding="utf-8") as file:
        json.dump(result, file, indent=2)
        file.write("\n")
