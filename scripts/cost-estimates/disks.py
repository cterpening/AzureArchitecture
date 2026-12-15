"""Exact additional retail meter identities for the observed native starter SKUs."""

# Map only explicit capacities. A performance override or different size needs review.
_DISK_SKUS = {
    ("Premium_LRS", 32): "P4 LRS",
    ("Premium_ZRS", 32): "P4 ZRS",
    ("Premium_LRS", 64): "P6 LRS",
    ("Premium_LRS", 1024): "P30 LRS",
    ("Premium_LRS", 2048): "P40 LRS",
    ("Premium_LRS", 128): "P10 LRS",
    ("Premium_LRS", 256): "P15 LRS",
    ("Premium_LRS", 512): "P20 LRS",
    ("Premium_ZRS", 128): "P10 ZRS",
    ("Premium_ZRS", 512): "P20 ZRS",
    ("Standard_LRS", 1024): "S30 LRS",
}
_B2 = "Starter_AppServiceLinuxB2"


def _disk_id(sku):
    return "Starter_Disk" + sku.replace(" ", "")


PROFILES = [
    (
        _disk_id(sku),
        "Storage",
        "Premium SSD Managed Disks" if sku.startswith("P") else "Standard HDD Managed Disks",
        sku,
        f"{sku} Disk",
        "1/Month",
    )
    # S10 is reviewed only for the managed Service Fabric data disk in workloads.py.
    for sku in (*_DISK_SKUS.values(), "S10 LRS")
] + [(_B2, "Azure App Service", "Azure App Service Basic Plan - Linux", "B2", "B2", "1 Hour")]


def _positive_int(value):
    if isinstance(value, str) and value.isdecimal():
        value = int(value)
    return value if type(value) is int and value > 0 else None


def map_resource(r, resources):
    """Return supplemental rows only. VM compute runs separately for the same resource."""
    kind, attrs, copies = r["type"], r["attrs"], r["count"]
    if kind == "azurerm_service_plan":
        if attrs.get("os_type") != "Linux" or attrs.get("sku_name") != "B2":
            return None
        workers = _positive_int(attrs.get("worker_count", 1))
        if not workers:
            return None
        note = f"Assume {workers * 730:,} Linux B2 worker-hours per plan. Apps share the plan."
        return [(_B2, {"Quantity": workers * copies * 730}, "capacity", note)], [
            "Check worker-hours after scaling, network transfer and storage."
        ]
    if kind == "azurerm_managed_disk":
        disk, label = attrs, "managed"
    elif kind in ("azurerm_linux_virtual_machine", "azurerm_windows_virtual_machine"):
        blocks = attrs.get("os_disk")
        if not isinstance(blocks, list) or len(blocks) != 1 or not isinstance(blocks[0], dict):
            return None
        disk, label = blocks[0], "OS"
    else:
        return None
    if "diff_disk_settings" in disk or "tier" in disk or "dynamic" in disk:
        return None
    size = _positive_int(disk.get("disk_size_gb"))
    sku = _DISK_SKUS.get((disk.get("storage_account_type"), size))
    if not sku:
        return None
    note = f"Monthly {label} disk count of {copies} on the {size} GiB {sku} tier."
    gaps = ["Check transactions, burst fees, disk sharing, snapshots and backup separately."]
    return [(_disk_id(sku), {"Quantity": copies}, "capacity", note)], gaps
