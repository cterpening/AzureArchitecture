"""Launch the installed WinForms class in separate Windows processes against an isolated profile."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=45).stdout.strip()


def main():
    csc = Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        app, harness = work / "ProfilePad.exe", work / "AppTest.exe"
        refs = ["/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll"]
        run(str(csc), "/nologo", "/target:winexe", "/out:" + str(app), *refs, str(ROOT / "ProfilePad.cs"))
        run(str(csc), "/nologo", "/target:exe", "/out:" + str(harness), "/reference:" + str(app), *refs,
            str(ROOT / "tests" / "ProfilePad.Tests.cs"))
        store = str(work / "user-profile")
        for message in ["Pilot saved on the first desktop", "Pilot reopened from another session"]:
            expected = hashlib.sha256(message.encode()).hexdigest().upper()
            assert run(str(harness), store, "save", message) == expected
            assert run(str(harness), store, "open", message) == expected
        assert (Path(store) / "AvdPilot/profile-note.txt").read_text() == message
        print("The compiled WinForms app saved and reopened two profile notes across four Windows processes.")


if __name__ == "__main__":
    main()
