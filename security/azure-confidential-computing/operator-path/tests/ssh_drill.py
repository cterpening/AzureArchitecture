"""Verify a two-hop operator login and a denied guest principal with real OpenSSH logs."""

import json
import subprocess
from uuid import uuid4

IMAGE = "lscr.io/linuxserver/openssh-server@sha256:ae9a29b4d2cc60991396f770ada9b63bff70dbbdc270975db8abf0d319109dcf"


def docker(*args, stdin=None, check=True):
    result = subprocess.run(
        ["docker", *args],
        input=None if stdin is None else stdin.encode("utf-8"),
        capture_output=True,
        timeout=45,
    )
    result.stdout = result.stdout.decode("utf-8")
    result.stderr = result.stderr.decode("utf-8")
    if check and result.returncode:
        raise RuntimeError(
            "Docker command failed: "
            + " ".join(args[:4])
            + "\n"
            + result.stderr
            + result.stdout
        )
    return result


def script(container, body, check=True):
    return docker("exec", "-i", container, "sh", "-eu", stdin=body, check=check)


def server(container, principal, ca, forward):
    setup = (
        """mkdir -p /run/sshd
adduser -D -s /bin/sh pilot
passwd -d pilot >/dev/null
ssh-keygen -q -t ed25519 -N '' -f /tmp/host
cat > /etc/ssh/pilot-ca.pub <<'END_CA'
"""
        + ca
        + """
END_CA
echo '"""
        + principal
        + """' > /etc/ssh/pilot-principals
cat > /tmp/sshd.conf <<'END_CONFIG'
Port 2222
HostKey /tmp/host
PidFile /tmp/sshd.pid
PermitRootLogin no
PasswordAuthentication no
PermitEmptyPasswords no
KbdInteractiveAuthentication no
UsePAM no
PubkeyAuthentication yes
TrustedUserCAKeys /etc/ssh/pilot-ca.pub
AuthorizedPrincipalsFile /etc/ssh/pilot-principals
AuthorizedKeysFile none
AllowUsers pilot
AllowAgentForwarding no
AllowTcpForwarding """
        + forward
        + """
LogLevel VERBOSE
END_CONFIG
/usr/sbin/sshd.pam -t -f /tmp/sshd.conf
/usr/sbin/sshd.pam -f /tmp/sshd.conf -E /tmp/guest-auth.log
cat /tmp/host.pub
"""
    )
    return script(container, setup).stdout.strip().splitlines()[-1]


def main():
    prefix = "operator-" + uuid4().hex[:10]
    outside, inside = prefix + "-client", prefix + "-guest"
    client, jump, guest = prefix + "-operator", prefix + "-jump", prefix + "-vm"
    nets = []
    containers = []
    try:
        for network in [outside, inside]:
            docker("network", "create", "--internal", network)
            nets.append(network)
        for name, network, alias in [
            (client, outside, "client"),
            (jump, outside, "gateway"),
            (guest, inside, "guest"),
        ]:
            docker(
                "run",
                "-d",
                "--name",
                name,
                "--network",
                network,
                "--network-alias",
                alias,
                "--entrypoint",
                "/bin/sh",
                IMAGE,
                "-c",
                "exec sleep 600",
            )
            containers.append(name)
        docker("network", "connect", inside, jump)
        ca = script(
            client,
            """cd /tmp
ssh-keygen -q -t ed25519 -N '' -f ca
for key in entry assigned observer; do
  ssh-keygen -q -t ed25519 -N '' -f "$key"
  ssh-keygen -q -s ca -I "$key" -n "$key" -V -1m:+5m "$key.pub"
done
cat ca.pub
""",
        ).stdout.strip()
        jump_key = server(jump, "entry", ca, "local")
        guest_key = server(guest, "assigned", ca, "no")
        gateway_ip = json.loads(docker("inspect", jump).stdout)[0]["NetworkSettings"][
            "Networks"
        ][inside]["IPAddress"]
        guest_ip = json.loads(docker("inspect", guest).stdout)[0]["NetworkSettings"][
            "Networks"
        ][inside]["IPAddress"]
        entries = "gateway " + jump_key + "\nguest " + guest_key
        config = """Host gateway
  HostName gateway
  HostKeyAlias gateway
  IdentityFile /tmp/entry
Host approved
  HostName guest
  HostKeyAlias guest
  IdentityFile /tmp/assigned
  ProxyJump gateway
Host denied
  HostName guest
  HostKeyAlias guest
  IdentityFile /tmp/observer
  ProxyJump gateway
Host *
  User pilot
  Port 2222
  BatchMode yes
  IdentitiesOnly yes
  ConnectTimeout 3
  UserKnownHostsFile /tmp/known
  StrictHostKeyChecking yes
"""
        script(
            client,
            "mkdir -p /root/.ssh\ncat > /tmp/known <<'END'\n"
            + entries
            + "\nEND\ncat > /root/.ssh/config <<'END'\n"
            + config
            + "END\nchmod 600 /root/.ssh/config\n",
        )
        ok = docker("exec", client, "ssh", "approved", "id", "-un", check=False)
        if ok.returncode:
            raise RuntimeError(
                ok.stderr
                + docker("exec", jump, "cat", "/tmp/guest-auth.log").stdout
                + docker("exec", guest, "cat", "/tmp/guest-auth.log").stdout
            )
        assert ok.stdout.strip() == "pilot"
        denied = docker("exec", client, "ssh", "denied", "id", "-un", check=False)
        assert denied.returncode == 255 and "Permission denied" in denied.stderr
        direct = docker(
            "exec",
            client,
            "ssh",
            "-o",
            "HostKeyAlias=guest",
            "-i",
            "/tmp/assigned",
            guest_ip,
            "true",
            check=False,
        )
        assert direct.returncode == 255 and any(
            e in direct.stderr.lower() for e in ("timed out", "unreachable", "no route")
        )
        logs = docker("exec", guest, "cat", "/tmp/guest-auth.log").stdout
        accepted = [
            line
            for line in logs.splitlines()
            if "Accepted publickey for pilot from " + gateway_ip in line
            and "assigned" in line
        ]
        assert accepted and 'Refusing certificate ID "observer"' in logs
        assert "Certificate does not contain an authorized principal" in logs
        assert any(
            "Failed publickey for pilot from " + gateway_ip in line
            and "ID observer" in line
            for line in logs.splitlines()
        )
        print(
            json.dumps(
                {
                    "principal": "assigned",
                    "guest": "pilot",
                    "via_gateway": True,
                    "direct_reachable": False,
                    "unassigned": "permission denied",
                    "guest_logged_accept": True,
                    "guest_logged_deny": True,
                }
            )
        )
    finally:
        for c in reversed(containers):
            docker("rm", "-f", c)
        for n in reversed(nets):
            docker("network", "rm", n)


if __name__ == "__main__":
    main()
