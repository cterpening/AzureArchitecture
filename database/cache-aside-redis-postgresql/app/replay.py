"""Drain a bounded number of committed invalidation intents using the app identity."""
import argparse

from services import cache, database
from workflow import Catalog

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--limit", type=int, default=100)
    args = parser.parse_args()
    if not 1 <= args.limit <= 10000:
        parser.error("--limit must be 1 to 10000")
    print(f"Processed {Catalog(database, cache).replay(args.limit)} pending key(s).")
