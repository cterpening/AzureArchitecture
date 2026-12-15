"""Guided inputs for the architecture quote engine. Excel checks entry, Python prices it."""

from dataclasses import dataclass
from textwrap import wrap

from openpyxl import Workbook
from openpyxl.formatting.rule import CellIsRule
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.workbook.properties import CalcProperties
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.worksheet.hyperlink import Hyperlink
from quote_profiles import PROFILES
from quote_selection import TITLES

INDEX = "Workloads"
INDEX_FIRST = 10
FIRST = 9
BASIS = ("Standalone", "Incremental")
REGIONS = {"eastus": "East US", "eastus2": "East US 2", "local": "Local site"}
LABELS = {
    "throughputUnitHours": "Event Hubs capacity",
    "ingressEvents": "Incoming events",
    "captureUnitHours": "Capture capacity",
    "replication": "Replication and receivers",
    "transfer": "Network traffic",
    "firewallHours": "Premium firewall",
    "export": "Export and processing",
    "workerHours": "Logic Apps WS1",
    "hotGBMonths": "Hot blob storage",
    "blobWrites": "Blob writes",
    "blobReads": "Blob reads",
    "queueWrites": "Queue writes",
    "mqExtras": "MQ and connectivity",
    "vcoreHours": "SQL Managed Instance",
    "imsExtras": "IMS runtime and storage",
    "s0Hours": "SQL S0 database",
    "nodeHours": "AKS workers",
    "clusterExtras": "Cluster overhead",
    "gateway": "Gateway and endpoints",
    "rehearsalHours": "SAP rehearsal",
    "licenses": "Software licenses",
    "media": "Installation and disks",
    "power": "Power environment",
    "registryHours": "Container registries",
    "release": "Release pipeline",
    "analyticsGB": "Analytics logs",
    "retainedGBMonths": "Extra log retention",
    "networkSecurity": "Other network protection",
    "activeVcpuHours": "Active session hosts",
    "users": "Desktop users",
    "local": "Local infrastructure",
    "sentinelGB": "Sentinel analysis",
    "defender": "Defender licenses",
    "operations": "Collectors and retention",
    "exchange": "Exchange users",
    "entra": "Entra users",
    "other": "Other licenses and mailboxes",
    "workloads": "Child workloads",
    "shared": "Shared services",
    "serverHours": "Protected servers",
    "accountHours": "Protected storage",
    "excessTransactions": "Extra transactions",
    "scannedGB": "Malware scanning",
    "remediation": "Remediation and backup",
    "cacheNodeHours": "Redis nodes",
    "runtime": "Cluster and relay",
    "storage": "Site storage",
    "compute": "Local nodes",
    "relay": "Reconnect traffic",
}


@dataclass(frozen=True)
class Field:
    key: str
    part: str
    label: str
    unit: str
    help: str
    whole: bool = False
    positive: bool = False
    depends_on: int | None = None


def questions(alias):
    result = []
    for item in PROFILES[alias].items:
        label = LABELS[item.key]
        base = FIRST + len(result)
        hint = item.hint
        if item.unit == "monthly allocation":
            hint = "Enter 1 for a monthly amount or 0 if covered. " + hint
        result.append(
            Field(
                item.key,
                "quantity",
                label,
                item.unit,
                hint,
                item.whole,
                item.shared is not None and item.medium != "0" and item.key != "captureUnitHours",
            )
        )
        if item.prior:
            result.append(
                Field(
                    item.key,
                    "prior",
                    "Other usage before this",
                    item.unit,
                    "Use the same billing scope and month. Enter 0 if no one else used the allowance or tier.",
                    depends_on=base,
                )
            )
        if not item.meters:
            result.append(
                Field(
                    item.key,
                    "unitUSD",
                    label + " price",
                    "USD per unit",
                    "Enter the agreed rate per unit. For one monthly allocation, enter the full monthly amount.",
                    depends_on=base,
                )
            )
            result.append(
                Field(
                    item.key,
                    "source",
                    label + " source",
                    "Reference",
                    "Name the quote or explain why the cost is already covered. Keep confidential details private.",
                )
            )
    return result


def status_formula(field, n):
    ref = f"D{n}"
    if field.part == "source":
        return f'=IF(LEN(TRIM({ref}))=0,"Missing",IF(ISTEXT({ref}),"Entered","Use text"))'
    checks = [f"{ref}<0", f"{ref}>=1E16", f"ROUND({ref},12)<>{ref}"]
    if field.whole:
        checks.append(f"INT({ref})<>{ref}")
    if field.unit == "monthly allocation":
        checks.append(f"AND({ref}<>0,{ref}<>1)")
    if field.positive:
        checks.append(f'AND($D$6="Standalone",{ref}=0)')
    blank = '"Missing"'
    if field.depends_on:
        first = f"D{field.depends_on}"
        blank = f'IF(AND(COUNT({first})=1,{first}=0),"Not needed","Missing")'
    return (
        f'=IF(ISBLANK({ref}),{blank},IF(COUNT({ref})=0,"Use a number",'
        f'IF(OR({",".join(checks)}),"Check value","Entered")))'
    )


def overview_formula(end):
    return (
        f'=IF(D6="",IF(COUNTA(D{FIRST}:D{end})=0,"","Choose basis"),'
        f'IF(AND(D6<>"Standalone",D6<>"Incremental"),"Check basis",'
        f'IF(COUNTIFS(E{FIRST}:E{end},"<>Entered",E{FIRST}:E{end},"<>Not needed")>0,'
        '"Needs input","Ready to price")))'
    )


NAVY = "233B50"
TEAL = "336B87"
BAND = "E6EFF4"
INPUT = "FFF1C9"
FONT = "Helvetica Neue"


def fill(color):
    return PatternFill("solid", fgColor=color)


def cell(
    sheet,
    ref,
    value,
    *,
    color=NAVY,
    bold=False,
    bg=None,
    align="left",
    size=10,
    italic=False,
    link=None,
    wrapped=False,
):
    c = sheet[ref]
    c.value = value
    c.font = Font(
        name=FONT,
        size=size,
        color=color,
        bold=bold,
        italic=italic,
        underline="single" if link else None,
    )
    c.alignment = Alignment(
        horizontal=align,
        vertical="center",
        wrap_text=wrapped,
        indent=1 if ref.startswith("F") and align == "left" else 0,
    )
    if bg:
        c.fill = fill(bg)
    if link:
        c.hyperlink = Hyperlink(ref=ref, location=link)
    return c


def page(book, name, title, widths, header, columns):
    sheet = book.create_sheet(name)
    sheet.sheet_view.showGridLines = False
    sheet.sheet_properties.pageSetUpPr.fitToPage = True
    sheet.page_setup.orientation = "landscape"
    sheet.page_setup.fitToWidth = 1
    sheet.page_setup.fitToHeight = 0
    margins = sheet.page_margins
    margins.left = margins.right = margins.top = margins.bottom = 0.25
    sheet.column_dimensions["A"].width = 2.83203125
    sheet.sheet_format.defaultRowHeight = 14
    sheet.row_dimensions[2].height = 23
    sheet.row_dimensions[4].height = 7
    for j, width in enumerate(widths, 2):
        sheet.column_dimensions[get_column_letter(j)].width = width
        sheet.cell(2, j).border = Border(bottom=Side(style="thin", color="A6C1CE"))
    cell(sheet, "B2", title, bold=True, size=14)
    cell(sheet, "B3", name, italic=True, color=TEAL)
    cell(sheet, "A" + str(header), "x", color="C4D2DC", align="center")
    for j, value in enumerate(columns, 2):
        letter = get_column_letter(j)
        c = cell(
            sheet, f"{letter}{header}", value, color="FFFFFF", bold=True, bg=NAVY, align="center"
        )
        c.border = Border(right=Side(style="thin", color="FFFFFF"))
    sheet.row_dimensions[header].height = 14
    sheet.freeze_panes = "C" + str(header + 1)
    sheet.print_title_rows = f"1:{header}"
    return sheet


def highlight(sheet, area, labels):
    for value in labels:
        sheet.conditional_formatting.add(
            area,
            CellIsRule(
                operator="equal",
                formula=[f'"{value}"'],
                font=Font(bold=True, color="8F251D"),
                fill=fill("FCE8E6"),
            ),
        )


def height(text, width):
    return max(14, 14 * len(wrap(text, width=width)))


def form(book, alias, index_row):
    p = PROFILES[alias]
    fields = questions(alias)
    end = FIRST + len(fields) - 1
    ws = page(
        book,
        TITLES[alias],
        "Monthly service inputs",
        [39, 24, 23, 20, 65],
        FIRST - 1,
        ["Cost item", "Unit", "Your entry", "Input check", "What to enter"],
    )
    ws.print_title_rows = None
    ws.print_area = "A1:A1"
    cell(ws, "B5", "Back to workloads", color=TEAL, link=f"'{INDEX}'!C{index_row}")
    cell(ws, "C5", "Location", bold=True)
    cell(ws, "D5", REGIONS[p.region], align="center", bg=BAND)
    cell(ws, "F5", p.scope, wrapped=True, italic=True)
    ws.row_dimensions[5].height = height(p.scope, 55)
    cell(ws, "B6", "Monthly cost basis", bold=True)
    cell(ws, "C6", "Set on Workloads", italic=True)
    basis = f"{INDEX}!C{index_row}"
    cell(ws, "D6", f'=IF({basis}="","",{basis})', align="center", color="008000", bg=BAND)
    cell(ws, "E6", overview_formula(end), align="right", color="000000", bold=True)
    cell(
        ws,
        "F6",
        "Enter 0 only for a confirmed zero. Leave unknown values blank.",
        italic=True,
        wrapped=True,
    )
    ws.row_dimensions[6].height = 28
    ws.row_dimensions[7].height = 6
    for n, field in enumerate(fields, FIRST):
        bg = "F2F6F8" if n % 2 else "FFFFFF"
        cell(ws, f"B{n}", field.label, bg=bg, wrapped=True)
        cell(ws, f"C{n}", field.unit, bg=bg)
        txt = field.part == "source"
        entry = cell(
            ws,
            f"D{n}",
            None,
            bg=INPUT,
            color="0000FF",
            align="left" if txt else "right",
            wrapped=txt,
        )
        entry.number_format = "@" if txt else "#,##0" if field.whole else "General"
        cell(ws, f"E{n}", status_formula(field, n), align="right", color="000000", bg=bg)
        cell(ws, f"F{n}", field.help, wrapped=True, bg=bg)
        ws.row_dimensions[n].height = max(height(field.help, 52), height(field.label, 32))
        if not txt:
            allocation = field.unit == "monthly allocation"
            rule = DataValidation(
                type="whole" if field.whole or allocation else "decimal",
                operator="between" if allocation else "greaterThanOrEqual",
                formula1="0",
                formula2="1" if allocation else None,
                allow_blank=True,
                showErrorMessage=True,
                showInputMessage=True,
            )
            rule.errorTitle = "Check this entry"
            rule.error = "Use a nonnegative " + ("whole number." if field.whole else "number.")
            if allocation:
                rule.error = "Enter 1 for the full monthly amount or 0 if already covered."
            rule.promptTitle = field.unit
            rule.prompt = field.help
            ws.add_data_validation(rule)
            rule.add(entry)
    highlight(ws, f"E{FIRST}:E{end}", ["Missing", "Check value", "Use text", "Use a number"])
    return ws


def workbook(aliases, basis=None):
    wb = Workbook()
    wb.remove(wb.active)
    wb.calculation = CalcProperties(
        calcMode="autoNoTable", iterate=True, iterateCount=100, iterateDelta=0.001
    )
    index = page(
        wb,
        INDEX,
        "Azure workload inputs",
        [34, 22, 22, 76],
        INDEX_FIRST - 1,
        ["Open workload", "Cost basis", "Input check", "Services and scope"],
    )
    index.sheet_properties.tabColor = TEAL
    for n, (title, description) in enumerate(
        (
            (
                "1. Choose a cost basis",
                "Standalone includes new capacity. Incremental includes only the extra cost of using existing services.",
            ),
            (
                "2. Open the workload",
                "Select a workload name below. Leave unused forms and their cost basis blank.",
            ),
            (
                "3. Check your entries",
                "Finish any missing values, then save the workbook. The estimator can also price an incomplete form.",
            ),
        ),
        5,
    ):
        cell(index, f"B{n}", title, bold=True)
        cell(index, f"C{n}", description)
        index.row_dimensions[n].height = 14
    index.row_dimensions[8].height = 7
    selector = DataValidation(
        type="list",
        formula1='"Standalone,Incremental"',
        allow_blank=True,
        showErrorMessage=True,
        error="Choose Standalone or Incremental.",
    )
    index.add_data_validation(selector)
    for row, alias in enumerate(aliases, INDEX_FIRST):
        ws = form(wb, alias, row)
        bg = "F2F6F8" if row % 2 == 0 else "FFFFFF"
        cell(
            index, f"B{row}", ws.title, color=TEAL, bold=True, bg=bg, link=f"'{ws.title}'!D{FIRST}"
        )
        selector.add(
            cell(
                index,
                f"C{row}",
                basis.title() if basis else None,
                bg=INPUT,
                color="0000FF",
                align="center",
            )
        )
        cell(index, f"D{row}", f"='{ws.title}'!E6", align="right", bg=bg, color="008000")
        scope = PROFILES[alias].scope
        cell(index, f"E{row}", scope, wrapped=True, bg=bg)
        index.row_dimensions[row].height = height(scope, 67)
    highlight(
        index,
        f"D{INDEX_FIRST}:D{INDEX_FIRST + len(aliases) - 1}",
        ["Choose basis", "Check basis", "Needs input"],
    )
    return wb
