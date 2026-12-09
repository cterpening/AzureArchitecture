#!/usr/bin/python3
"""Cloud-init runs this once per lab VM after first boot, using only local packages."""
from contextlib import closing
import socket
import time


def check(address):
    try:
        with closing(socket.create_connection((address, 22), timeout=3)) as connection:
            with connection.makefile("rb") as stream:
                return stream.read(4) == b"SSH-"
    except OSError:
        return False


def main():
    pending = {"IPv4": "@@PEER4@@", "IPv6": "@@PEER6@@"}
    deadline = time.monotonic() + 600
    with open("/dev/console", "w", buffering=1) as console:
        while pending and time.monotonic() < deadline:
            for family, address in pending.copy().items():
                if check(address):
                    print(f"DUALSTACK {family} {address} TCP/22 PASS", file=console)
                    del pending[family]
            if pending:
                time.sleep(5)
        for family, address in pending.items():
            print(f"DUALSTACK {family} {address} TCP/22 TIMEOUT", file=console)


if __name__ == "__main__":
    main()
