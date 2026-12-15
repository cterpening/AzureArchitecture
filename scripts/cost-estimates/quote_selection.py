"""Select distinct quote forms by exact names. A plus narrows a single entry."""

import re
from collections import defaultdict

from quote_profiles import PROFILES

TITLES = {
    "cdc": "Mainframe CDC",
    "tic-export": "TIC export",
    "ibm-mq": "IBM MQ",
    "ims": "IMS rehost",
    "zos": "zOS OLTP",
    "sap": "SAP automation",
    "skytap": "Skytap Power",
    "aks-release": "AKS release",
    "network-security": "Network security",
    "avd-local": "AVD on Azure Local",
    "xdr": "Defender XDR",
    "exchange": "Exchange pilot",
    "vending": "Subscription vending",
    "benchmark": "Defender benchmark",
    "connected": "Arc connected journal",
    "edge": "Arc edge journal",
}

# A service identifies candidate forms, including forms with owner-supplied prices.
# Keep shared names together so list order never decides which workload wins.
_NAMES = {
    "cdc tic-export": (
        "Event Hubs|Azure Event Hubs|Event Hub|Azure Event Hub|EventHubs|Event Hubs Standard"
        "|Standard Event Hubs"
    ),
    "ibm-mq skytap": "Storage|Azure Storage|Blob Storage|Azure Blob Storage|Hot LRS|Block Blobs",
    "ims zos": "SQL|Azure SQL",
    "zos aks-release": "AKS|Azure Kubernetes Service|D4s v3|Standard_D4s_v3",
    "zos aks-release sap": "VM|VMs|Virtual Machines|Azure Virtual Machines",
    "network-security avd-local exchange vending": (
        "Log Analytics|Azure Log Analytics|Azure Monitor|Analytics Logs|Log Analytics Workspace"
    ),
    "xdr benchmark": "Defender|Microsoft Defender|Defender for Cloud|Microsoft Defender for Cloud",
    "connected edge": (
        "Arc|Azure Arc|Arc enabled Kubernetes|Azure Arc enabled Kubernetes"
        "|Adaptive apps|Redis|Journal|Radius"
    ),
    "cdc": (
        "Change data capture|Db2 CDC|Event Hubs Capture|Azure Event Hubs Capture"
        "|Capture|Kafka|Qlik Replicate|Precisely"
    ),
    "tic-export": "TIC|TIC 3.0|Firewall|Azure Firewall|Azure Firewall Premium|Firewall export",
    "ibm-mq": (
        "MQ|Logic Apps|Azure Logic Apps|Logic Apps Standard|Azure Logic Apps Standard|WS1"
        "|Azure Queue Storage|Queue Storage|Storage Queue|Storage Queues|Queues v2"
    ),
    "ims": (
        "Raincode|Raincode IMS|IMSql|SQL MI|Azure SQL MI|SQLMI"
        "|SQL Managed Instance|Azure SQL Managed Instance"
    ),
    "zos": "z/OS|z/OS OLTP|SQL Database|Azure SQL Database|SQL S0|SQL Database S0|Azure SQL DB",
    "sap": "SAP on Azure|SUSE automation|SAP HANA|SAP rehearsal",
    "skytap": "Skytap on Azure|IBM Power|AIX|IBM i",
    "aks-release": (
        "AKS pipeline|Azure Pipelines|Azure DevOps|ACR|Azure Container Registry|Container Registry"
    ),
    "network-security": (
        "Network security module|Network Security Group|Network Security Groups"
        "|NSG|NSGs|NSG diagnostics"
    ),
    "avd-local": (
        "AVD|Azure Virtual Desktop|Azure Virtual Desktop on Azure Local|Azure Local"
        "|Windows Virtual Desktop"
    ),
    "xdr": (
        "Microsoft Defender XDR|Sentinel|Azure Sentinel|Microsoft Sentinel"
        "|Defender for Endpoint|Microsoft Defender for Endpoint"
    ),
    "exchange": "Exchange Online|Entra ID|Microsoft Entra ID|Conditional Access|PIM",
    "vending": "Subscription provisioning|Azure subscription vending|Landing zone",
    "benchmark": (
        "Workload benchmark|Defender for Servers|Microsoft Defender for Servers"
        "|Defender for Storage|Microsoft Defender for Storage|Defender for Servers P2"
    ),
    "connected": (
        "Arc connected|Connected journal|Managed Redis|Azure Managed Redis"
        "|Redis Cache|Azure Managed Redis Balanced|Balanced B3"
    ),
    "edge": "Arc edge|Edge journal|Local journal|In-cluster journal",
}


def _key(text):
    return re.sub(r"[\s_-]+", " ", text.strip().replace("\\", "/").rstrip("/").casefold())


def _index():
    index = defaultdict(set)
    for case, profile in PROFILES.items():
        for name in (case, profile.path, TITLES[case]):
            index[_key(name)].add(case)
    for cases, names in _NAMES.items():
        for name in names.split("|"):
            index[_key(name)].update(cases.split())
    return dict(index)


_INDEX = _index()


def _choices(ids):
    return ", ".join(f"{case} ({TITLES[case]})" for case in PROFILES if case in ids)


def _resolve(entry):
    if not isinstance(entry, str) or not entry.strip():
        raise ValueError("Supply a nonempty workload ID, path or service name.")
    names = [name.strip() for name in entry.split("+")]
    if not all(names):
        raise ValueError("Supply a name on both sides of each +.")
    unknown = [name for name in names if _key(name) not in _INDEX]
    if unknown:
        raise ValueError(
            "Unknown name "
            + ", ".join(map(repr, unknown))
            + ". Valid IDs include "
            + ", ".join(PROFILES)
            + "."
        )
    matches = [_INDEX[_key(name)] for name in names]
    candidates = set.intersection(*matches)
    if not candidates:
        choices = _choices(set.union(*matches))
        raise ValueError(
            f"No single workload covers this group. Use separate entries from {choices}."
        )
    if len(candidates) > 1:
        choices = _choices(candidates)
        raise ValueError(f"Ambiguous name. Choose from {choices} or narrow with +.")
    return next(iter(candidates))


def select(entries: list[str]) -> list[str]:
    """Resolve each entry independently. Reject the full request if any entry is unclear."""
    if not isinstance(entries, list) or not entries:
        raise ValueError("Provide a list with at least one workload ID, path or service name.")
    selected = []
    errors = []
    for position, entry in enumerate(entries, 1):
        try:
            case = _resolve(entry)
        except ValueError as error:
            errors.append(f"Entry {position}. {error}")
            continue
        if case not in selected:
            selected.append(case)
    if errors:
        raise ValueError("\n".join(errors))
    return selected
