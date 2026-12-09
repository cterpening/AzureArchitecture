#!/bin/sh
set -eu
mkdir -p /run/sshd /root/.ssh
cp /fixture-server/host /tmp/fixture-host-key
chmod 600 /tmp/fixture-host-key
cp /fixture-server/client.pub /root/.ssh/authorized_keys
chmod 700 /root/.ssh
chmod 600 /root/.ssh/authorized_keys
passwd -d root >/dev/null
git config --system --add safe.directory /repo.git
exec /usr/sbin/sshd -D -e -p 2222 -h /tmp/fixture-host-key \
  -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no -o PermitEmptyPasswords=no \
  -o PermitRootLogin=prohibit-password -o AllowTcpForwarding=no -o PermitTTY=no \
  -o 'ForceCommand=git-upload-pack /repo.git'
