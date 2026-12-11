"""Generate a four-frame lossless video with an intentional presentation-time gap."""
import argparse
from fractions import Fraction
from pathlib import Path

import av
from PIL import Image


def create(path):
    with av.open(str(path), "w", format="matroska") as output:
        stream = output.add_stream("ffv1", rate=10)
        stream.width, stream.height, stream.pix_fmt = 64, 48, "bgr0"
        for pts, color in ((0, (230, 18, 20)), (1, (224, 22, 23)), (3, (22, 230, 28)), (4, (20, 221, 25))):
            frame = av.VideoFrame.from_image(Image.new("RGB", (64, 48), color))
            frame.pts, frame.time_base = pts, Fraction(1, 10)
            for packet in stream.encode(frame):
                output.mux(packet)
        for packet in stream.encode():
            output.mux(packet)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    create(parser.parse_args().output)
