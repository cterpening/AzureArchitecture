"""Generate Raincode IMSql artifacts in a fresh local directory on the entitled worker."""
import argparse
from pathlib import Path
import re
import subprocess

SOURCE = Path(__file__).resolve().parent / "source"


def commands(database, output):
    if not re.fullmatch("IMSPilot[A-Za-z0-9_]{1,24}", database):
        raise ValueError("Use the name of a freshly provisioned IMSPilot database.")
    return [["IMSql.DbGenerator", ":DbName=" + database, ":Files=" + str(SOURCE / "PILOTDB.DBD"),
             ":CreateDatabase=False", ":OutputDir=" + str(output)],
            ["IMSql.Psb", "-OutputDirectory=" + str(output), str(SOURCE / "IMSPILOT.PSB")]]


def generate(database, output):
    actions = commands(database, output)
    output.mkdir()
    for action in actions:
        subprocess.run(action, check=True)
    sql = output / (database + ".sql")
    projects = list(output.rglob("*.csproj"))
    psbs = list(output.rglob("*.xml"))
    if not sql.is_file() or not sql.stat().st_size or len(projects) != 1 or not any(p.stem.upper() == "IMSPILOT" for p in psbs):
        raise RuntimeError("The DBD/PSB generators did not produce the expected SQL, project and translated PSB.")
    dlls = output / "assemblies"
    subprocess.run(["dotnet", "build", str(projects[0]), "--output", str(dlls)], check=True)
    if not any(x.stem.upper() == "PILOTDB" for x in dlls.glob("*.dll")):
        raise RuntimeError("Missing generated DbContext assembly.")
    print("Generated " + str(sql) + " and the IMSql DbContext and translated PSB under " + str(output))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    generate(args.database, args.output.resolve())
