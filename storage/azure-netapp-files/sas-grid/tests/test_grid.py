"""Cross-check the SAS group/receipt and mount contracts using a real disk-backed SQL query."""
from contextlib import closing
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from run_grid import check, placement


class Grid(unittest.TestCase):
    def test_aggregate(self):
        rows = 250000
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            with closing(sqlite3.connect(work / "reference.db")) as db, db:
                db.execute("create table survey(number integer, region integer, amount integer)")
                db.executemany("insert into survey values (?,?,?)", ((i, i % 32, i % 997) for i in range(1, rows+1)))
                groups = list(db.execute("select region,count(*),sum(amount) from survey group by region order by region"))
                total, = db.execute("select sum(amount) from survey").fetchone()
            grouped = "\n".join(",".join(map(str, row)) for row in groups)
            report = f"release=9.04.01M8P01182023\nobservations={rows}\ntotal={total}\nwrite_seconds=2\nscan_seconds=1\nwork_path={work/'SAS_work_1'}"
            result = check(report, grouped, rows, 2 * 1048576, work)
            self.assertEqual((result["groups"], result["total"], result["scan_mib_per_second"]), (32, total, 2.0))
            for bad in (grouped + "\n" + grouped.splitlines()[0], grouped.rsplit("\n", 1)[0]):
                with self.assertRaises(ValueError):
                    check(report, bad, rows, 2 * 1048576, work)
            for key, changed in (("9.04.01M8", "9.04.01M7"), ("scan_seconds=1", "scan_seconds=0")):
                with self.assertRaises(ValueError):
                    check(report.replace(key, changed), grouped, rows, 2 * 1048576, work)
            print(f"SQLite aggregated {rows} observations into {len(groups)} regions, total {total}.")

    def test_storage_placement(self):
        export, device = "10.10.1.4:/vol-sasgrid", "/dev/nvme1n1p1"
        data = dict(source=export, fstype="nfs", options="rw,hard,vers=3", target="/sasdata")
        work = dict(source=device, fstype="xfs", options="rw,noatime", target="/saswork")
        boot = dict(source="/dev/sda1", fstype="xfs", options="rw", target="/")
        placement(data, work, export, device, boot)
        for d,w in ((dict(data, options="rw,vers=4.1"),work),(dict(data, options="ro,vers=3"),work),
                    (data,data),(data,boot),(dict(data,source="other:/vol"),work)):
            with self.assertRaises(ValueError):
                placement(d,w,export,device,boot)
