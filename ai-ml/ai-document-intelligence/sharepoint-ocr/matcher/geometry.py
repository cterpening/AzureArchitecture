"""Associate Document Intelligence words with the most-overlapping detected object on the same page."""
import math

from shapely.geometry import Polygon, box
from shapely.strtree import STRtree


def number(value):
    if not isinstance(value, (int, float)) or isinstance(value, bool) or not math.isfinite(value):
        raise ValueError("Expected a finite coordinate")
    return value


def dimensions(page):
    width, height = number(page["width"]), number(page["height"])
    if min(width, height) <= 0 or page["unit"] not in ("pixel", "inch"):
        raise ValueError("Expected positive Document Intelligence page dimensions in pixels or inches")
    return width, height


def polygon(coords, width, height):
    if coords and isinstance(coords[0], dict):
        coords = [n for pt in coords for n in (pt["x"], pt["y"])]
    if len(coords) < 6 or len(coords) % 2:
        raise ValueError("Invalid polygon")
    poly = Polygon([(number(x) / width, number(y) / height) for x, y in zip(coords[::2], coords[1::2])])
    if not poly.is_valid or poly.area <= 0:
        raise ValueError("Degenerate word or detection polygon")
    return poly


def detector_objects(payload):
    result = payload.get("responsev2", payload).get("predictionOutput", payload)
    for name in ("results", "objects", "Objects", "predictions"):
        if isinstance(result.get(name), list):
            return result[name]
    raise ValueError("Object detector response is missing its detection array")


def object_record(obj, index, pages, detector_unit, sizes):
    record = {k.lower(): v for k, v in obj.items()}
    page_id = record.get("pagenumber", 1)
    if page_id not in pages:
        raise ValueError("Detection references an unknown page")
    page = pages[page_id]
    if detector_unit == "normalized":
        width, height = 1, 1
    elif detector_unit == page["unit"]:
        width, height = dimensions(page)
    else:
        # A rasterized PDF uses pixels for detection but inches for Document Intelligence.
        # Independent normalization requires the actual raster dimensions, never an assumed DPI.
        frame = sizes.get(str(page_id), {})
        if frame.get("unit") != detector_unit:
            raise ValueError("Provide the source detection frame dimensions when OCR uses a different unit")
        width, height = dimensions(frame)
    label = record.get("tagname") or record.get("objectname") or record.get("name") or record.get("displayname")
    if not isinstance(label, str) or not label.strip():
        raise ValueError("Detected object is missing its label")
    if "polygon" in record:
        geom = polygon(record["polygon"], width, height)
    else:
        raw = record.get("boundingbox", record.get("coordinates", record))
        coords = {k.lower(): number(raw[k]) for k in raw if k.lower() in {"left", "top", "width", "height"}}
        if coords.get("width", 0) <= 0 or coords.get("height", 0) <= 0:
            raise ValueError("Invalid object box dimensions")
        l, t = coords["left"], coords["top"]
        geom = box(l / width, t / height, (l + coords["width"]) / width, (t + coords["height"]) / height)
    if any(v < -1e-6 or v > 1.000001 for v in geom.bounds):
        raise ValueError("Detection is outside the page; verify coordinate units")
    confidence = record.get("confidence", record.get("confidencescore"))
    if confidence is not None and not 0 <= number(confidence) <= 1:
        raise ValueError("Invalid detection confidence")
    return geom, {"object": index + 1, "page": page_id, "label": label, "coordinates": list(geom.exterior.coords)[:-1],
                  "confidence": confidence, "words": []}


def match(request):
    if not isinstance(request, dict) or not all(isinstance(request.get(key), dict) for key in ("ocr", "detections")):
        raise ValueError("Expected object detector and OCR response objects")
    ocr = request["ocr"]
    if ocr.get("status", "succeeded").lower() != "succeeded":
        raise ValueError("Document Intelligence analysis did not succeed")
    result = ocr.get("analyzeResult", ocr)
    pages = {page["pageNumber"]: page for page in result["pages"]}
    if not pages or len(pages) != len(result["pages"]):
        raise ValueError("Expected distinct Document Intelligence pages")
    unit = request["detectorUnit"]
    if unit not in ("pixel", "inch", "normalized"):
        raise ValueError("Unknown detector unit")
    objects = detector_objects(request["detections"])
    records = [object_record(obj, i, pages, unit, request.get("detectorPages", {})) for i, obj in enumerate(objects)]
    ambiguous = 0
    for page_id, page in pages.items():
        width, height = dimensions(page)
        pool = [record for record in records if record[1]["page"] == page_id]
        if not pool:
            continue
        index = STRtree([geom for geom, _ in pool])
        # Both APIs used the same uncropped original. DI's page.angle describes reading orientation;
        # the returned quadrilaterals already use original-page coordinates.
        for word in sorted(page["words"], key=lambda w: w["span"]["offset"]):
            shape = polygon(word["polygon"], width, height)
            hits = sorted(((shape.intersection(pool[i][0]).area / shape.area, int(i))
                           for i in index.query(shape)), reverse=True)
            if not hits or hits[0][0] <= 1e-9:
                continue
            if len(hits) > 1 and math.isclose(hits[0][0], hits[1][0], abs_tol=1e-8):
                ambiguous += 1
                continue
            pool[hits[0][1]][1]["words"].append(word["content"])
    matches = []
    for _, record in records:
        words = record.pop("words")
        if words:
            matches.append({**record, "text": " ".join(words)})
    return {"matches": matches, "text": "\n".join(f'{r["label"]}: {r["text"]}' for r in matches),
            "reviewReason": "Ambiguous overlapping objects" if ambiguous else ("" if matches else "No words within detected objects")}
