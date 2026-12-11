#!/bin/sh
# Prepare a generalized Debian or Ubuntu gallery image in the image builder.
set -eu
src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y frr wireguard-tools iproute2 python3-venv
sed -i 's/^bgpd=no$/bgpd=yes/' /etc/frr/daemons
install -d /opt/azure-edge
python3 -m venv /opt/azure-edge/venv
/opt/azure-edge/venv/bin/pip install 'azure-identity>=1.19,<2' 'azure-keyvault-secrets>=4.9,<5'
install -m 0644 "$src/activate.py" "$src/routing.py" "$src/tunnel.py" /opt/azure-edge/
install -m 0644 "$src/azure-edge.service" /etc/systemd/system/azure-edge.service
systemctl daemon-reload
