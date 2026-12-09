"""Initialize one privately reachable WordPress pod using the current kubectl context."""
import argparse
from getpass import getpass
import json
from pathlib import Path
import subprocess

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--context", required=True)
    parser.add_argument("--title", required=True)
    parser.add_argument("--user", required=True)
    parser.add_argument("--email", required=True)
    args = parser.parse_args()
    password = getpass("New WordPress site owner password: ")
    if len(password) < 16:
        parser.error("Use a generated owner password of at least 16 characters.")
    script = Path(__file__).with_name("install.php").read_text(encoding="utf-8").removeprefix("<?php")
    subprocess.run(["kubectl", "--context", args.context, "-n", "wordpress", "exec", "-i",
                    "deployment/wordpress", "-c", "wordpress", "--", "php", "-r", script],
                   input=json.dumps({"title": args.title, "user": args.user, "email": args.email,
                                     "password": password}), text=True, check=True)
