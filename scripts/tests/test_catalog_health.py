from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class CatalogHealth(unittest.TestCase):
    @unittest.skipUnless(shutil.which("pwsh"), "requires PowerShell 7")
    def test_head_fallback_and_transport_error_are_reported(self):
        checker = Path(__file__).resolve().parents[1] / "check-catalog-coverage.ps1"
        with tempfile.TemporaryDirectory() as folder:
            work = Path(folder)
            catalog = work / "catalog.yaml"
            catalog.write_text("entries:\n" + "".join(
                f"  - id: {key}\n    title: {key}\n    path: test/{key}\n"
                f"    source: https://example.invalid/{key}\n"
                for key in ("transport", "fallback", "slow", "missing")
            ), encoding="utf-8")
            runner = work / "run.ps1"
            runner.write_text("""
param($Checker, $Catalog, $Report)
function Invoke-WebRequest {
    param($Uri, $Method, $TimeoutSec, $ErrorAction, [switch]$UseBasicParsing, [switch]$SkipHttpErrorCheck)
    if ($Uri.EndsWith('/transport')) { throw [System.Net.Http.HttpRequestException]::new('connection failed') }
    if ($Uri.EndsWith('/missing')) { return @{StatusCode = 404} }
    if ($Method -eq 'Head' -and $Uri.EndsWith('/slow')) { throw [System.Threading.Tasks.TaskCanceledException]::new() }
    if ($Method -eq 'Head') { return @{StatusCode = 405} }
    return @{StatusCode = 200}
}
& $Checker -CatalogPath $Catalog -OutputPath $Report -ThrottleMs 0
exit $LASTEXITCODE
""", encoding="utf-8")
            report = work / "health.md"
            result = subprocess.run(["pwsh", "-NoProfile", "-File", str(runner), str(checker),
                                     str(catalog), str(report)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn("OK: 2  Broken: 2", result.stdout)
            output = report.read_text(encoding="utf-8-sig")
            self.assertIn("connection failed", output)
            self.assertIn("HTTP 404", output)
