#!/bin/sh
# Run as root during creation of a generalized, Python-enabled Linux gallery image.
set -eu
src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
getent group vm-tiers >/dev/null || groupadd --system vm-tiers
id -u vm-tiers >/dev/null 2>&1 || useradd --system --gid vm-tiers --no-create-home --shell /usr/sbin/nologin vm-tiers
install -d -m 0755 /opt/vm-tiers
python3 -m venv /opt/vm-tiers/venv
/opt/vm-tiers/venv/bin/pip install -r "$src/requirements.txt"
install -m 0644 "$src/service.py" /opt/vm-tiers/service.py
install -m 0644 "$src/vm-tiers.service" /etc/systemd/system/vm-tiers.service
systemctl daemon-reload
