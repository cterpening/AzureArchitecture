"""Verify the ready service, all four known predictions and invalid input handling."""
import argparse
import json
from urllib.error import HTTPError
from urllib.request import urlopen


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:8080")
    base = parser.parse_args().url.rstrip("/")

    def get(path):
        with urlopen(base + path, timeout=10) as response:
            return json.load(response)

    ready = get("/ready")
    assert ready["ready"] and ready["device"]
    for left, right in [(0, 0), (0, 1), (1, 0), (1, 1)]:
        result = get(f"/predict?left={left}&right={right}")
        assert result == {"model": "xor-v1", "device": ready["device"], "prediction": left ^ right}
    for path in ["/predict?left=2&right=1", "/predict?left=1", "/predict?left=0&left=1&right=0"]:
        try:
            get(path)
        except HTTPError as exc:
            assert exc.code == 400, exc.code
        else:
            raise AssertionError(f"Invalid input accepted at {path}")
    print(f"Verified four predictions and three rejected inputs on {ready['device']}.")


if __name__ == "__main__":
    main()
