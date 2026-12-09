"""Generate a synthetic PDF with one embedded figure for a repeatable ingestion check."""
import argparse
from pathlib import Path
import zlib


def figure():
    width, height = 100, 40
    rows = []
    for y in range(height):
        row = bytearray()
        for x in range(width):
            if 7 <= x <= 31 and 8 <= y <= 32:
                rgb = (34, 95, 180)
            elif 68 <= x <= 92 and 8 <= y <= 32:
                rgb = (220, 110, 25)
            elif (31 < x < 68 and 19 <= y <= 21) or (57 < x < 68 and abs(y - 20) <= 67 - x):
                rgb = (35, 35, 35)
            else:
                rgb = (255, 255, 255)
            row.extend(rgb)
        rows.append(bytes(row))
    return width, height, rows


def sample_pdf():
    width, height, rows = figure()
    def stream(options, data):
        return b"<< " + options + b" /Length " + str(len(data)).encode() + b" >>\nstream\n" + data + b"\nendstream"
    diagram = stream(f"/Type /XObject /Subtype /Image /Width {width} /Height {height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode".encode(),
                     zlib.compress(b"".join(rows)))
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 320 180] /Contents 4 0 R /Resources << /XObject << /Fig 5 0 R >> /Font << /F1 6 0 R >> >> >>",
        stream(b"", b"BT /F1 12 Tf 22 144 Td (Figure 1: Service handoff) Tj ET\nq 250 0 0 100 20 20 cm /Fig Do Q"),
        diagram,
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    pdf = bytearray(b"%PDF-1.4\n")
    offsets = []
    for number, obj in enumerate(objects, 1):
        offsets.append(len(pdf))
        pdf.extend(f"{number} 0 obj\n".encode() + obj + b"\nendobj\n")
    xref = len(pdf)
    pdf.extend(f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode())
    for offset in offsets:
        pdf.extend(f"{offset:010d} 00000 n \n".encode())
    pdf.extend(f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return bytes(pdf)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    with parser.parse_args().output.open("xb") as out:
        out.write(sample_pdf())
