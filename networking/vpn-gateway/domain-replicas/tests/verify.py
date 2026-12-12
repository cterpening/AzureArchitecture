"""Join two replicas to a disposable AD forest and obtain a fresh service ticket with the branch and first replica offline."""

import argparse
from contextlib import ExitStack
import ipaddress
import json
import secrets
import subprocess
import time
from uuid import uuid4

DNS = "office.example.test"
REALM = DNS.upper()
NC = "DC=office,DC=example,DC=test"


def docker(*args, data=None, check=True):
    result = subprocess.run(
        ["docker", *args],
        input=data.encode("utf-8") if data is not None else None,
        capture_output=True,
        timeout=150,
    )
    result.stdout = result.stdout.decode("utf-8", errors="replace")
    result.stderr = result.stderr.decode("utf-8", errors="replace")
    if check and result.returncode:
        raise RuntimeError(f"Docker {args[0]} failed: {result.stderr[-1600:]}")
    return result


def wait(check, context):
    end = time.monotonic() + 150
    while time.monotonic() < end:
        if check():
            return
        time.sleep(1)
    raise RuntimeError("Timed out waiting for " + context)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--image", default="hybrid-directory-lab:local")
    image = parser.parse_args().image
    prefix = "forest-" + uuid4().hex[:9]
    password = "A9!" + secrets.token_urlsafe(22)
    user_secret = "Example-" + secrets.token_hex(12) + "!9"
    with ExitStack() as stack:
        net = prefix + "-net"
        docker("network", "create", "--internal", net)
        stack.callback(docker, "network", "rm", net, check=False)
        subnet = ipaddress.ip_network(
            json.loads(docker("network", "inspect", net).stdout)[0]["IPAM"]["Config"][
                0
            ]["Subnet"]
        )
        if subnet.num_addresses < 256:
            raise RuntimeError(
                "The local drill requires a Docker subnet with at least 256 addresses"
            )
        ip = lambda n: str(subnet.network_address + n)

        def start(name, role, n, dns):
            full = prefix + "-" + name
            docker(
                "run",
                "-d",
                "--name",
                full,
                "--hostname",
                name,
                "--domainname",
                DNS,
                "--network",
                net,
                "--network-alias",
                name + "." + DNS,
                "--ip",
                ip(n),
                "--dns",
                dns,
                "-e",
                "DRILL_PASSWORD=" + password,
                "-e",
                "NODE_ADDRESS=" + ip(n),
                image,
                role,
            )
            stack.callback(docker, "rm", "-fv", full, check=False)
            return full

        def exec_(server, *args, data=None, check=True):
            return docker("exec", "-i", server, *args, data=data, check=check)

        def ready(server, addr):
            def check():
                state = docker(
                    "inspect", "-f", "{{.State.Status}}", server
                ).stdout.strip()
                if state == "exited":
                    out = docker("logs", "--tail", "45", server, check=False)
                    raise RuntimeError(
                        (out.stdout + out.stderr)
                        .replace(password, "[redacted]")
                        .replace(user_secret, "[redacted]")
                    )
                ldap = exec_(
                    server,
                    "ldapsearch",
                    "-LLL",
                    "-x",
                    "-H",
                    "ldap://" + addr,
                    "-s",
                    "base",
                    "-b",
                    "",
                    "defaultNamingContext",
                    check=False,
                )
                return (
                    ldap.returncode == 0
                    and NC in ldap.stdout
                    and (
                        addr
                        in exec_(
                            server,
                            "dig",
                            "+short",
                            "@" + addr,
                            server[len(prefix) + 1 :] + "." + DNS,
                            "A",
                            check=False,
                        ).stdout.split()
                    )
                )

            wait(check, server)

        branch = start("branch", "forest", 10, ip(10))
        ready(branch, ip(10))
        exec_(branch, "samba-tool", "sites", "create", "AzureEast")
        azsub = str(ipaddress.ip_network(ip(128) + "/25"))
        exec_(branch, "samba-tool", "sites", "subnet", "create", azsub, "AzureEast")
        a = start("azdc1", "replica", 130, ip(10))
        ready(a, ip(130))
        b = start("azdc2", "replica", 131, ip(10))
        ready(b, ip(131))
        exec_(branch, "samba-tool", "user", "create", "analyst", user_secret)
        for dc in (a, b):
            host = dc[len(prefix) + 1 :] + "." + DNS
            exec_(
                dc,
                "env",
                "PASSWD=" + password,
                "samba-tool",
                "drs",
                "replicate",
                host,
                "branch." + DNS,
                NC,
                "-U",
                "OFFICE\\Administrator",
            )
            assert (
                "dn: CN=analyst,"
                in exec_(dc, "samba-tool", "user", "show", "analyst").stdout
            )
            exec_(dc, "samba_dnsupdate", "--use-samba-tool")
        for partition in ("DC=ForestDnsZones," + NC, "DC=DomainDnsZones," + NC):
            exec_(
                b,
                "env",
                "PASSWD=" + password,
                "samba-tool",
                "drs",
                "replicate",
                "azdc2." + DNS,
                "azdc1." + DNS,
                partition,
                "-U",
                "OFFICE\\Administrator",
            )
        client = start("client", "client", 140, ip(131))
        sites = exec_(
            client,
            "dig",
            "+short",
            "@" + ip(131),
            "_ldap._tcp.AzureEast._sites.dc._msdcs." + DNS,
            "SRV",
        ).stdout.lower()
        assert "azdc1." + DNS in sites and "azdc2." + DNS in sites, sites
        docker("stop", branch)
        docker("stop", a)
        host = "azdc2." + DNS
        conf = f"[libdefaults]\n default_realm = {REALM}\n rdns = false\n dns_lookup_kdc = false\n[realms]\n {REALM} = {{\n kdc = {host}\n }}\n"
        exec_(client, "sh", "-c", "cat > /tmp/krb5.conf", data=conf)

        def kerberos(*args, data=None):
            return exec_(
                client,
                "env",
                "KRB5_CONFIG=/tmp/krb5.conf",
                "KRB5CCNAME=FILE:/tmp/analyst.ccache",
                *args,
                data=data,
            )

        assert (
            ip(131)
            in exec_(client, "dig", "+short", "@" + ip(131), host, "A").stdout.split()
        )
        kerberos("kinit", "analyst@" + REALM, data=user_secret + "\n")
        assert "kvno" in kerberos("kvno", "ldap/" + host + "@" + REALM).stdout
        found = kerberos(
            "ldapsearch",
            "-N",
            "-LLL",
            "-Y",
            "GSSAPI",
            "-H",
            "ldap://" + host,
            "-b",
            NC,
            "(sAMAccountName=analyst)",
            "sAMAccountName",
        )
        assert "sAMAccountName: analyst" in found.stdout, found.stdout
        exec_(b, "samba-tool", "group", "add", "RegionalReceipt")
        docker("start", branch)
        ready(branch, ip(10))
        exec_(
            branch,
            "env",
            "PASSWD=" + password,
            "samba-tool",
            "drs",
            "replicate",
            "branch." + DNS,
            host,
            NC,
            "-U",
            "OFFICE\\Administrator",
        )
        assert (
            "RegionalReceipt"
            in exec_(branch, "samba-tool", "group", "show", "RegionalReceipt").stdout
        )
        print(
            "Both Azure-site replicas received the new account. With the origin and first replica stopped, private DNS, a fresh Kerberos service ticket and an authenticated LDAP query succeeded. A new group created during the outage replicated back to the origin after reconnection."
        )


if __name__ == "__main__":
    main()
