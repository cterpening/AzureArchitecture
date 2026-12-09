import unittest

import pyarrow as pa
from bson import ObjectId, json_util
from pyarrow import parquet

from mirror import change_row, encode, row


class FormatTests(unittest.TestCase):
    def test_bson_round_trip_and_row_markers(self):
        key = ObjectId()
        doc = {"_id": key, "nested": [ObjectId(), 1.5]}
        table = parquet.read_table(pa.BufferReader(encode([row(key, doc), row(key, None)])))
        self.assertEqual(table.column_names, ["source_id", "document_json", "__rowMarker__"])
        saved, deleted = table.to_pylist()
        self.assertEqual((saved["source_id"], saved["__rowMarker__"]), (str(key), 4))
        self.assertEqual(json_util.loads(saved["document_json"]), doc)
        self.assertEqual((deleted["document_json"], deleted["__rowMarker__"]), (None, 2))

    def test_rejects_unrepresentable_events(self):
        key = ObjectId()
        for data in [{"operationType": "drop"}, {"operationType": "update", "fullDocument": None},
                     {"operationType": "delete", "documentKey": {"_id": 5}},
                     {"operationType": "replace", "documentKey": {"_id": key}, "fullDocument": {"_id": ObjectId()}}]:
            with self.subTest(event=data), self.assertRaises(ValueError):
                change_row(data)

    def test_oversized_row_stops_before_publication(self):
        key = ObjectId()
        with self.assertRaisesRegex(ValueError, "4 MiB"):
            row(key, {"_id": key, "text": "a" * (4 * 1024 * 1024)})
