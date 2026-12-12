"""Check tracked source, data, static assets and local documentation links."""
import argparse
import csv
from collections import Counter
from functools import lru_cache
from html.parser import HTMLParser
from io import StringIO
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from urllib.parse import unquote, urlsplit
import xml.etree.ElementTree as ET

from markdown_it import MarkdownIt
from PIL import Image
import yaml

ROOT = Path(__file__).resolve().parents[1]


class HtmlLinks(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []

    def handle_starttag(self, tag, attrs):
        attr = {"a": "href", "link": "href", "img": "src", "script": "src", "iframe": "src"}.get(tag)
        target = dict(attrs).get(attr)
        if target:
            self.links.append(target)


def document_links(path, markdown):
    text = path.read_text(encoding="utf-8-sig")
    html = HtmlLinks()
    if path.suffix.lower() == ".html":
        html.feed(text)
        return html.links
    links = []
    for token in markdown.parse(text):
        if token.type == "html_block":
            html.feed(token.content)
        for child in token.children or []:
            if child.type in {"link_open", "image"}:
                links.append(child.attrGet("href" if child.type == "link_open" else "src"))
            elif child.type == "html_inline":
                html.feed(child.content)
    return links + html.links


@lru_cache(maxsize=32768)
def missing_path(folder, local_path, root):
    dest = (folder / local_path).resolve()
    return not dest.is_relative_to(root) or not dest.exists()


def missing_link(path, target, root):
    # Fragment IDs, browser routes, and absolute URLs resolve outside the local file tree.
    parts = urlsplit(target)
    if parts.scheme or parts.netloc or not parts.path or parts.path.startswith("/") or "{{" in target:
        return False
    return missing_path(path.parent, unquote(parts.path), root)


def published_copy(path, root):
    # Historical review previews are byte copies of packages at a different depth.
    parts = path.relative_to(root).parts
    if parts[:2] != ("ADLC_Docs", "architecture") or "preview" not in parts:
        return None
    relative = Path(*parts[parts.index("preview") + 1:])
    if len(relative.parts) < 2:
        return None
    case, *rest = relative.parts
    directory = root / "ADLC_Docs" / "diagrams" / "architecture" / case
    contents = path.read_bytes()
    return next((candidate for candidate in sorted(directory.glob("*/" + "/".join(rest)))
                 if candidate.read_bytes() == contents), None)


def chart_files(files):
    charts = {Path(name).parent: [] for name in files if Path(name).name == "Chart.yaml"}
    templates = set()
    for name in files:
        path = Path(name)
        # A nested dependency is also input to its parent chart.
        for parent in path.parents:
            if parent not in charts:
                continue
            relative = path.relative_to(parent)
            charts[parent].append(relative)
            if relative.parts[0] == "templates":
                templates.add(path)
    return charts, templates


def render_chart(helm, root, chart, members, fixture):
    with TemporaryDirectory() as temp:
        stage = Path(temp) / "chart"
        for member in members:
            target = stage / member
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(root / chart / member, target)
        command = [helm, "template", "audit", str(stage), "--namespace", "helm-audit", "--include-crds"]
        if fixture is not None:
            command.extend(["--values", str(root / fixture)])
        output = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", timeout=90)
        if output.returncode:
            raise ValueError(output.stderr.strip() or f"Helm exited with code {output.returncode}")
        documents = [doc for doc in yaml.safe_load_all(output.stdout) if doc is not None]
        for doc in documents:
            if not isinstance(doc, dict) or not doc.get("apiVersion") or not doc.get("kind"):
                raise ValueError("Rendered YAML contains a document without a Kubernetes apiVersion or kind.")
        return len(documents)


def audit(root, helm=None):
    files = os.fsdecode(subprocess.check_output(["git", "ls-files", "-z"], cwd=root)).split("\0")[:-1]
    markdown = MarkdownIt("commonmark").enable("table")
    totals = Counter()
    checked = Counter()
    errors = []
    charts, templates = chart_files(files)
    helm_charts = []
    tracked = set(files)
    for chart, members in sorted(charts.items()):
        fixture = chart.parent / "tests" / (chart.name + "-audit-values.yaml")
        if fixture.as_posix() not in tracked:
            fixture = None
        report = {"chart": chart.as_posix(), "template_files": sum(f.parts[0] == "templates" for f in members),
                  "status": "not_run", "rendered_manifests": None}
        if helm is not None:
            try:
                report["rendered_manifests"] = render_chart(helm, root, chart, members, fixture)
                report["status"] = "rendered"
            except (OSError, ValueError, subprocess.TimeoutExpired, yaml.YAMLError) as error:
                report["status"] = "failed"
                errors.append({"file": (chart / "Chart.yaml").as_posix(), "reason": str(error)})
        helm_charts.append(report)
    missing = []
    previews = []
    for name in files:
        path = root / name
        ext = path.suffix.lower()
        totals[ext or "(no extension)"] += 1
        if Path(name) in templates:
            continue
        try:
            links = []
            if ext == ".json":
                json.loads(path.read_text(encoding="utf-8-sig"))
            elif ext in {".yaml", ".yml"}:
                list(yaml.safe_load_all(path.read_text(encoding="utf-8-sig")))
            elif ext in {".svg", ".drawio", ".csproj", ".xml"}:
                tree = ET.parse(path)
                if ext in {".svg", ".drawio"}:
                    links = [value for element in tree.iter() for key, value in element.attrib.items()
                             if key.rsplit("}", 1)[-1] in {"href", "link"} and value and not value.startswith("data:")]
            elif ext in {".png", ".jpg", ".jpeg"}:
                with Image.open(path) as image:
                    image.verify()
            elif ext == ".py":
                compile(path.read_bytes(), name, "exec")
            elif ext in {".md", ".html"}:
                links = document_links(path, markdown)
            elif ext == ".csv":
                rows = list(csv.reader(StringIO(path.read_text(encoding="utf-8-sig")), strict=True))
                if rows and any(len(r) != len(rows[0]) for r in rows):
                    raise ValueError("inconsistent column count")
            else:
                continue
            broken = [href for href in sorted(set(links)) if missing_link(path, href, root)]
            if broken:
                package = published_copy(path, root)
                if package:
                    unresolved = [href for href in broken if missing_link(package, href, root)]
                    previews.append({"file": name, "identical_package": package.relative_to(root).as_posix(),
                                     "links_resolving_only_from_package": len(broken) - len(unresolved)})
                    broken = unresolved
                missing.extend({"file": name, "target": href} for href in broken)
            checked[ext] += 1
        except (OSError, SyntaxError, ValueError, csv.Error, ET.ParseError, yaml.YAMLError) as error:
            errors.append({"file": name, "reason": str(error)})
    return {"tracked_files": len(files), "tracked_by_extension": dict(sorted(totals.items())),
            "parsed_by_extension": dict(sorted(checked.items())), "parse_errors": errors,
            "helm_template_files": len(templates), "helm_charts": helm_charts,
            "archived_previews": previews, "unresolved_local_links": missing}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--helm", help="Helm executable for chart rendering (auto-detected by default)")
    selection.add_argument("--skip-helm", action="store_true", help="Run static checks and report charts as unrendered")
    args = parser.parse_args()
    helm = None if args.skip_helm else args.helm or shutil.which("helm")
    report = audit(ROOT, helm)
    if args.output:
        args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{report['tracked_files']} tracked files; {len(report['parse_errors'])} parse errors; "
          f"{len(report['unresolved_local_links'])} unresolved local links.")
    charts = report["helm_charts"]
    rendered = [chart for chart in charts if chart["status"] == "rendered"]
    print(f"{report['helm_template_files']} tracked Helm template files across {len(charts)} charts. "
          f"Rendered {len(rendered)} charts and verified {sum(c['rendered_manifests'] for c in rendered)} manifests. "
          f"{sum(c['status'] == 'not_run' for c in charts)} charts unrendered.")
    for error in report["parse_errors"]:
        print(error)
    return bool(report["parse_errors"] or report["unresolved_local_links"])


if __name__ == "__main__":
    sys.exit(main())
