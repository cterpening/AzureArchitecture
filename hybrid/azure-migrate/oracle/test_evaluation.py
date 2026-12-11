"""Exercise the documented evaluation query contract with synthetic ZDM 26.1 output."""

from argparse import Namespace
from pathlib import Path
import tempfile
import unittest

from check_evaluation import command, report


class Evaluation(unittest.TestCase):
    def test_job_and_required_phases(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "accepted.rsp"
            path.write_text("MIGRATION_METHOD=OFFLINE_LOGICAL\n", encoding="utf-8")
            opts = Namespace(
                cli="zdmcli",
                source_node="source",
                source_sid="TEST",
                source_user="oracle",
                source_key=Path("/keys/source"),
                target_node="target",
                target_user="opc",
                target_key=Path("/keys/target"),
            )
            args = command(opts, path)
            self.assertEqual(args[-1], "-eval")
            self.assertEqual(args[args.index("-rsp") + 1], str(path.resolve()))
            text = (
                f'Job ID: 71\nJob Type: "EVAL"\nCurrent status: SUCCEEDED\n'
                f"Scheduled job command: \"zdmcli migrate database -rsp '{path.as_posix()}' -eval\"\n"
            )
            for phase in (
                "VALIDATE_SRC",
                "VALIDATE_TGT",
                "PRE_MIGRATION_ADVISOR",
                "VALIDATE_DATAPUMP_SETTINGS_SRC",
                "VALIDATE_DATAPUMP_SETTINGS_TGT",
            ):
                text += f"ZDM_{phase} .... COMPLETED\n"
            self.assertEqual(report(text, 71, path)["status"], "SUCCEEDED")
            for tampered in (
                text.replace("71", "72"),
                text.replace('"EVAL"', '"MIGRATE"'),
                text.replace("SUCCEEDED", "EXECUTING"),
                text.replace(" -eval", ""),
                text.replace("accepted.rsp", "other.rsp"),
                text.replace(
                    "ZDM_VALIDATE_SRC .... COMPLETED", "ZDM_VALIDATE_SRC .... FAILED"
                ),
                text.replace("ZDM_PRE_MIGRATION_ADVISOR .... COMPLETED", ""),
            ):
                with self.subTest(tampered=tampered), self.assertRaises(ValueError):
                    report(tampered, 71, path)


if __name__ == "__main__":
    unittest.main()
