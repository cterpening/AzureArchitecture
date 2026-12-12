from pathlib import Path
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from revision import NS, export, verify


def write(path, code, item_label="MASTER", rev_label=None, tag="one", master=None):
    root = ET.Element(NS + "PLMXML", {"schemaVersion": "6"})
    for key, item, rev in [(tag, "QA-111", code), ("other", "UNRELATED", code)]:
        product = ET.SubElement(root, NS+"Product", {"id": "p"+key, "productId": item})
        ET.SubElement(product,NS+"ApplicationRef", {"application":"Teamcenter", "label":item_label if key == tag else "other"})
        revision = ET.SubElement(root, NS+"ProductRevision", {"id":"r"+key, "masterRef":master or "#p"+key, "revision":rev})
        ET.SubElement(revision,NS+"ApplicationRef", {"application":"Teamcenter","label":rev_label or "REV"+rev+item})
    ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)


class Revision(unittest.TestCase):
    def test_revision_round_trip(self):
        with tempfile.TemporaryDirectory() as tmp:
            before, saved, second = [Path(tmp)/name for name in ("a.xml","b.xml","confirmed.xml")]
            write(before,"A")
            write(saved,"B")
            write(second,"B",tag="second")
            a, b = export(before,"QA-111","A"), export(saved,"QA-111","B")
            self.assertEqual(verify(a,b,export(second,"QA-111","B"))["item"],"QA-111")
            for bad in (a, b):
                with self.assertRaises(ValueError): verify(a,b,bad)
            write(second,"B",item_label="other-master",tag="second")
            with self.assertRaisesRegex(ValueError, "same Teamcenter product"): verify(a,b,export(second,"QA-111","B"))
            write(second,"B",rev_label="different",tag="second")
            with self.assertRaisesRegex(ValueError,"persisted revision"): verify(a,b,export(second,"QA-111","B"))

    def test_reject_unrelated_revision(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"part.xml"
            write(path,"B",master="#pother")
            with self.assertRaisesRegex(ValueError,"selected product"): export(path,"QA-111","B")
            path.write_text('<!DOCTYPE evil><PLMXML/>')
            with self.assertRaisesRegex(ValueError,"DTD"): export(path,"QA-111","B")
