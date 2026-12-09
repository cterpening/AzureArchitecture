"""Create or rotate the least-privilege WordPress user from a MySQL-connected host."""
import argparse
from getpass import getpass
import os
import re
import subprocess


def user_sql(password):
    # A restricted random alphabet makes the secret unambiguous in MySQL literals.
    if not re.fullmatch(r"[A-Za-z0-9_-]{32,128}", password):
        raise ValueError("The wordpress-db-password secret must be 32–128 letters, digits, dashes or underscores.")
    return (
        f"CREATE USER IF NOT EXISTS 'wpapp'@'%' IDENTIFIED BY '{password}' REQUIRE SSL;\n"
        f"ALTER USER 'wpapp'@'%' IDENTIFIED BY '{password}' REQUIRE SSL;\n"
        "GRANT ALL PRIVILEGES ON `wordpress`.* TO 'wpapp'@'%';\n"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", required=True, help="The deployment's mysql hostname")
    parser.add_argument("--ssl-ca", required=True, help="Trusted CA bundle for Azure MySQL")
    args = parser.parse_args()
    admin = getpass("MySQL wpbootstrap password: ")
    sql = user_sql(getpass("Existing wordpress-db-password Key Vault secret: "))
    subprocess.run(
        ["mysql", "--no-defaults", "--host", args.host, "--user", "wpbootstrap",
         "--ssl-mode=VERIFY_IDENTITY", "--ssl-ca", args.ssl_ca, "--batch"],
        env={**os.environ, "MYSQL_PWD": admin}, input=sql, text=True, check=True,
    )


if __name__ == "__main__":
    main()
