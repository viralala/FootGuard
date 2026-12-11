"""Rebuild the demo database from scratch: python scripts/seed_demo.py [--days 60]"""

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.db import init_db  # noqa: E402
from app.simulator.seed import seed  # noqa: E402

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--days", type=int, default=60)
    args = ap.parse_args()
    init_db()
    out = seed(days=args.days)
    print(json.dumps(out["metrics"], indent=2))
