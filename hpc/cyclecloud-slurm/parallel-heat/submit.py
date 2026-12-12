"""Submit the temperature sweep to a Slurm partition. The shared directory must already be mounted on every node."""

import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

WORKLOAD = Path(__file__).resolve().parent / "workload"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shared", type=Path)
    parser.add_argument("--partition", required=True)
    args = parser.parse_args()
    run = Path(tempfile.mkdtemp(prefix="heat-", dir=args.shared.resolve(strict=True)))
    for name in ["heat.py", "run.sbatch"]:
        shutil.copyfile(WORKLOAD / name, run / name)
    log = run / "job-%j.log"
    try:
        result = subprocess.run(
            [
                "sbatch",
                "--wait",
                "--parsable",
                "--partition",
                args.partition,
                "--chdir",
                str(run),
                "--output",
                str(log),
                "--export",
                "ALL,HEAT_WORK=" + str(run),
                str(run / "run.sbatch"),
            ],
            text=True,
            capture_output=True,
            check=True,
        )
    except subprocess.CalledProcessError as error:
        raise RuntimeError(
            f"Slurm rejected or failed the job in {run}. {error.stderr.strip()}"
        ) from error
    job = result.stdout.strip().split(";")[0]
    if not job.isdecimal():
        raise ValueError(f"Unexpected sbatch receipt: {job}")
    print((run / f"job-{job}.log").read_text().strip())
    print(run / "results" / job)


if __name__ == "__main__":
    main()
