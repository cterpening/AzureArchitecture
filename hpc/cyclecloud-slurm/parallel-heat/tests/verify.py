"""Run the same submission and serial comparison in a real Slurm controller and two workers."""

from pathlib import Path
import subprocess
import time
from uuid import uuid4


def main():
    root = Path(__file__).resolve().parents[1]
    cmd = [
        "docker",
        "compose",
        "-p",
        "thermal-" + uuid4().hex[:10],
        "-f",
        str(root / "tests/compose.yaml"),
    ]

    def run(*args, check=True):
        return subprocess.run(
            [*cmd, *args], capture_output=True, text=True, check=check, timeout=160
        )

    try:
        run("up", "-d")
        for _ in range(100):
            result = run(
                "exec",
                "-T",
                "controller",
                "sinfo",
                "-N",
                "-h",
                "-t",
                "idle",
                "-o",
                "%N",
                check=False,
            )
            if set(result.stdout.split()) == {"worker1", "worker2"}:
                break
            time.sleep(0.5)
        else:
            raise RuntimeError(
                "Slurm workers did not register: " + run("logs", "--tail", "10").stdout
            )
        job = run(
            "exec",
            "-T",
            "--user",
            "analyst",
            "controller",
            "python3",
            "/opt/submit.py",
            "/work",
            "--partition",
            "cpu",
            check=False,
        )
        if job.returncode:
            raise RuntimeError(
                job.stderr
                + run(
                    "exec",
                    "-T",
                    "controller",
                    "sh",
                    "-c",
                    "cat /work/heat-*/job-*.log 2>/dev/null",
                    check=False,
                ).stdout
                + run("logs", "--tail", "8").stdout
            )
        lines = job.stdout.strip().splitlines()
        assert (
            "2 nodes, 12 profiles and 396 temperatures agree" in job.stdout
        ), job.stdout
        result_dir = lines[-1]
        tamper = "import json,pathlib,sys;p=pathlib.Path(sys.argv[1])/'rank-0.json';r=json.loads(p.read_text());r['rows'][0]['profile'][1]+=1;p.write_text(json.dumps(r))"
        run(
            "exec",
            "-T",
            "--user",
            "analyst",
            "controller",
            "python3",
            "-c",
            tamper,
            result_dir,
        )
        rejected = run(
            "exec",
            "-T",
            "--user",
            "analyst",
            "controller",
            "python3",
            "/opt/workload/heat.py",
            "compare",
            result_dir,
            check=False,
        )
        assert (
            rejected.returncode
            and "differ from the serial reference" in rejected.stderr
        )
        print(lines[0] + " A changed temperature failed independent reconciliation.")
    finally:
        run("down", "-v", "--remove-orphans")


if __name__ == "__main__":
    main()
