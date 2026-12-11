"""Check the deployed controls, private DNS answers and TCP routes from a runtime host."""
import argparse
import ipaddress
import json
from pathlib import Path
import shutil
import socket
import subprocess


def azure(*args):
    executable = shutil.which("az")
    if not executable:
        raise RuntimeError("Install Azure CLI on the private verification host.")
    return json.loads(subprocess.check_output([executable, *args, "--only-show-errors", "-o", "json"], text=True))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resource-group", required=True)
    parser.add_argument("--factory", required=True)
    parser.add_argument("--region", required=True, help="Lowercase Azure region code")
    parser.add_argument("--config", required=True, type=Path)
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    group = args.resource_group
    account, sql = config["storageName"], config["sqlServerName"]
    for kind, name in (("Microsoft.DataFactory/factories", args.factory), ("Microsoft.Sql/servers", sql),
                       ("Microsoft.Storage/storageAccounts", account)):
        actual = azure("resource", "show", "-g", group, "-n", name, "--resource-type", kind)
        if actual["properties"].get("publicNetworkAccess") != "Disabled":
            raise RuntimeError(f"Public access is enabled or unknown on {name}")
    hosts = {"dataFactory": (f"{args.factory}.{args.region}.datafactory.azure.net", 443), "portal": ("adf.azure.com", 443),
             "sqlServer": (f"{sql}.database.windows.net", 1433), "dfs": (f"{account}.dfs.core.windows.net", 443),
             "blob": (f"{account}.blob.core.windows.net", 443)}
    for subresource, (host, port) in hosts.items():
        endpoint = azure("network", "private-endpoint", "show", "-g", group, "-n", f"pep-{args.factory}-{subresource}")
        [connection] = endpoint["privateLinkServiceConnections"]
        if connection["privateLinkServiceConnectionState"]["status"] != "Approved":
            raise RuntimeError(f"Approve private endpoint {subresource}")
        [nic] = endpoint["networkInterfaces"]
        addresses = {ipaddress.ip_address(c["privateIPAddress"])
                     for c in azure("network", "nic", "show", "--ids", nic["id"])["ipConfigurations"]}
        resolved = {ipaddress.ip_address(addr[4][0]) for addr in socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)}
        if not resolved or not resolved.issubset(addresses):
            raise RuntimeError(f"{host} resolved to {resolved}. Expected endpoint addresses {addresses}")
        for address in resolved:
            with socket.create_connection((str(address), port), timeout=8):
                pass
        print(f"{host}:{port} reached its approved private endpoint")


if __name__ == "__main__":
    main()
