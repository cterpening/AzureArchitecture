"""Small synthetic warehouse forms with known single-word field values."""
from io import BytesIO
from PIL import Image, ImageDraw, ImageFont


FIELDS = ("Ticket", "Destination")
TRAIN = [("RQ101", "Albany"), ("RQ102", "Austin"), ("RQ103", "Denver"), ("RQ104", "Dayton"), ("RQ105", "Boston")]
HOLDOUT = [("RQ901", "Tulsa"), ("RQ902", "Reno")]


def render(ticket, destination):
    image = Image.new("RGB", (900, 500), "white")
    pen = ImageDraw.Draw(image)
    font = ImageFont.load_default(size=36)
    pen.text((65, 55), "Warehouse transfer", fill="black", font=font)
    for i, (label, value) in enumerate(zip(FIELDS, (ticket, destination))):
        y = 185 + i * 100
        pen.text((65, y), label + ":", fill="black", font=font)
        pen.text((365, y), value, fill="black", font=font)
    output = BytesIO()
    image.save(output, format="PNG")
    return output.getvalue()
