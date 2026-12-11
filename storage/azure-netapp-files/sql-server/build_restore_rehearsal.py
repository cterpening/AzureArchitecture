"""Generate a SQLCMD rehearsal with uniquely named source, backup, and restored files."""
import argparse
from pathlib import Path, PureWindowsPath
import uuid

def unc(value):
    if any(ord(c) < 32 or c in '<>:"|?*' for c in value) or "/" in value or "$(" in value:
        raise ValueError("Supply an ordinary UNC with a server, share and database subdirectory.")
    # Reject ambiguous path segments before PureWindowsPath can normalize them.
    if not value.startswith("\\\\") or any(s in ("", ".", "..") or s.endswith((" ", ".")) for s in value[2:].split("\\")):
        raise ValueError("UNC paths cannot contain empty, relative, or ambiguous segments.")
    p = PureWindowsPath(value)
    if not p.drive.startswith("\\\\") or len(p.parts) < 2:
        raise ValueError("Specify the dedicated subdirectory below a real SMB share.")
    return p

def literal(value):
    return "N'" + str(value).replace("'", "''") + "'"

def render(data, log, backup, run):
    data, log, backup = map(unc, (data, log, backup))
    if len({path.drive.casefold() for path in (data, log, backup)}) != 3:
        raise ValueError("Use separate data and log shares and an independent backup share.")
    token = uuid.UUID(str(run)).hex
    source, restored = "AnfSource_" + token, "AnfRestore_" + token
    src_mdf, src_ldf = literal(data / (source + ".mdf")), literal(log / (source + ".ldf"))
    dst_mdf, dst_ldf = literal(data / (restored + ".mdf")), literal(log / (restored + ".ldf"))
    bak = literal(backup / (source + ".bak"))
    return f""":ON ERROR EXIT
USE [master];
GO
IF DB_ID(N'{source}') IS NOT NULL OR DB_ID(N'{restored}') IS NOT NULL
    THROW 50001, 'An evidence database already exists. Generate a fresh rehearsal.', 1;
GO
CREATE DATABASE [{source}]
    ON PRIMARY (NAME=N'AnfData', FILENAME={src_mdf})
    LOG ON (NAME=N'AnfLog', FILENAME={src_ldf});
GO
CREATE TABLE [{source}].dbo.RecoveryMarker (id uniqueidentifier PRIMARY KEY);
INSERT INTO [{source}].dbo.RecoveryMarker VALUES ('{run}');
GO
BACKUP DATABASE [{source}] TO DISK={bak} WITH COPY_ONLY, CHECKSUM;
GO
RESTORE VERIFYONLY FROM DISK={bak} WITH CHECKSUM;
GO
RESTORE DATABASE [{restored}] FROM DISK={bak}
    WITH MOVE N'AnfData' TO {dst_mdf}, MOVE N'AnfLog' TO {dst_ldf}, CHECKSUM, RECOVERY;
GO
IF NOT EXISTS (SELECT 1 FROM [{restored}].dbo.RecoveryMarker WHERE id='{run}')
    THROW 50002, 'Restored marker does not match the source.', 1;
IF (SELECT COUNT(*) FROM sys.master_files WHERE database_id=DB_ID(N'{restored}')
    AND ((type_desc='ROWS' AND physical_name={dst_mdf}) OR (type_desc='LOG' AND physical_name={dst_ldf}))) <> 2
    THROW 50003, 'Restored files are outside their intended data and log paths.', 1;
DBCC CHECKDB ([{restored}]) WITH NO_INFOMSGS, ALL_ERRORMSGS;
SELECT DB_NAME(database_id) AS database_name, type_desc, physical_name FROM sys.master_files
    WHERE database_id IN (DB_ID(N'{source}'),DB_ID(N'{restored}')) ORDER BY database_id, file_id;
SELECT id AS restored_marker FROM [{restored}].dbo.RecoveryMarker;
GO
"""

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("data", "log", "backup"):
        parser.add_argument("--" + name, required=True, help=f"UNC for the prepared {name} directory.")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        run = uuid.uuid4()
        sql = render(args.data, args.log, args.backup, run)
        with args.output.open("x", encoding="utf-8-sig") as file:
            file.write(sql)
    except (OSError, ValueError) as e:
        parser.exit(1, str(e) + "\n")
    print(f"Review {args.output} for rehearsal {run}. The generated script keeps the databases and backup for inspection.")

if __name__ == "__main__":
    main()
