"""Exercise the federation and edit contract against an independent SQLite feature store."""
from contextlib import closing
from pathlib import Path
import hashlib
import json
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from feature_edit import edit, from_pro


PORTAL = "https://enterprise.example.test/portal"
SERVER = "https://gis.example.test/gis"
LAYER = SERVER + "/rest/services/QA/FieldSurveys/FeatureServer/0"
LOGIN = {"token": "portal-session-fixture", "referer": "https://pro.example.test"}


class FeatureEdit(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.db = Path(folder.name) / "features.db"
        with closing(sqlite3.connect(self.db)) as connection, connection:
            connection.execute("create table features (oid integer primary key, label text, x real, y real)")
            connection.execute("insert into features values (11, null, -77.03, 38.89)")
        self.edits = 0

    def service(self, url, data, referer):
        self.assertEqual(referer, LOGIN["referer"])
        if url == PORTAL + "/sharing/rest/generateToken":
            self.assertEqual(data["token"], LOGIN["token"])
            if data["serverUrl"] != SERVER:
                raise ValueError("unregistered")
            return {"token": "server-scoped-fixture"}
        self.assertEqual(data["token"], "server-scoped-fixture")
        if url == LAYER:
            return {"objectIdField": "OID", "fields": [{"name": "qa", "type": "esriFieldTypeString", "editable": True, "length": 40}]}
        with closing(sqlite3.connect(self.db)) as connection, connection:
            if url == LAYER + "/query":
                row = connection.execute("select * from features where oid=?", (int(data["objectIds"]),)).fetchone()
                features = [{"attributes": {"OID": row[0], "qa": row[1]}, "geometry": {"x": row[2], "y": row[3]}}] if row else []
                return {"features": features}
            self.assertEqual(url, LAYER + "/applyEdits")
            update, = json.loads(data["updates"])
            self.assertEqual(set(update), {"attributes"})
            attributes = update["attributes"]
            self.assertEqual(set(attributes), {"qa", "OID"})
            self.assertEqual(data["rollbackOnFailure"], "true")
            count = connection.execute("update features set label=? where oid=?", (attributes["qa"], attributes["OID"])).rowcount
            self.edits += count
            return {"updateResults": [{"success": count == 1, "objectId": attributes["OID"]}]}

    def run_edit(self, layer=LAYER, before=None, marker="gis-017", oid=11, transport=None):
        return edit(PORTAL, layer, LOGIN, oid, "qa", before, marker, transport or self.service)

    def test_edit_and_retry(self):
        receipt = self.run_edit()
        self.assertEqual(receipt, self.run_edit())
        self.assertEqual(self.edits, 1)
        with closing(sqlite3.connect(self.db)) as connection, connection:
            self.assertEqual(connection.execute("select * from features").fetchone(), (11, "gis-017", -77.03, 38.89))
        geometry = b'{"x":-77.03,"y":38.89}'
        self.assertEqual(receipt["geometry_sha256"], hashlib.sha256(geometry).hexdigest())
        self.assertNotIn("token", json.dumps(receipt))

    def test_stale_missing_or_unregistered(self):
        self.run_edit()
        for kwargs in ({"marker": "second"}, {"oid": 99}, {"layer": LAYER.replace("gis.example", "other.example")}):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                self.run_edit(**kwargs)
        self.assertEqual(self.edits, 1)

    def test_geometry_change_is_detected(self):
        def disturbed(url, data, referer):
            result = self.service(url, data, referer)
            if url.endswith("/applyEdits"):
                with closing(sqlite3.connect(self.db)) as connection, connection:
                    connection.execute("update features set x=0 where oid=11")
            return result
        with self.assertRaisesRegex(ValueError, "unchanged geometry"):
            self.run_edit(transport=disturbed)

    def test_requires_real_pro_identity_and_matching_project_layer(self):
        arcpy = Mock()
        arcpy.GetActivePortalURL.return_value = PORTAL
        arcpy.GetSigninToken.return_value = LOGIN
        arcpy.GetInstallInfo.return_value = {"ProductName": "ArcGISPro", "Version": "3.6"}
        arcpy.ProductInfo.return_value = "ArcInfo"
        project = arcpy.mp.ArcGISProject.return_value
        project.filePath = "survey.aprx"
        view, layer = Mock(), Mock()
        view.name, layer.name = "Surveys", "Inspections"
        view.listLayers.return_value = [layer]
        layer.isFeatureLayer = True
        layer.dataSource = "FeatureService connection"
        layer.connectionProperties = {"connection_info": {"url": LAYER.rsplit("/", 1)[0]}, "dataset": "0"}
        project.listMaps.return_value = [view]
        args = ("survey.aprx", "Surveys", "Inspections", PORTAL, LAYER, 11, "qa", None, "gis-017")
        def connected(*values):
            return edit(*values, transport=self.service)
        with patch.dict(sys.modules, arcpy=arcpy), patch("feature_edit.edit", side_effect=connected):
            self.assertEqual(from_pro(*args)["pro_version"], "3.6")
            layer.connectionProperties["dataset"] = "1"
            with self.assertRaisesRegex(ValueError, "another data source"):
                from_pro(*args)
            arcpy.ProductInfo.return_value = "NotInitialized"
            with self.assertRaisesRegex(ValueError, "licensed"):
                from_pro(*args)
