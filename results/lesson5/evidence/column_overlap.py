#!/usr/bin/env python3
import argparse
import json
import os
import sys
import urllib.parse
import urllib.request


def fetch_values(base, key, table, column, limit):
    values = []
    offset = 0
    page = 1000
    while len(values) < limit:
        qs = urllib.parse.urlencode({"select": column, "limit": min(page, limit - len(values)), "offset": offset})
        req = urllib.request.Request(f"{base}/rest/v1/{table}?{qs}", headers={"apikey": key, "Authorization": f"Bearer {key}"})
        with urllib.request.urlopen(req, timeout=30) as resp:
            rows = resp.read().decode()
        import json
        data = json.loads(rows)
        if not data:
            break
        values.extend(row.get(column) for row in data)
        if len(data) < page:
            break
        offset += len(data)
    return set(v for v in values if v is not None)


def main():
    parser = argparse.ArgumentParser(description="Compare sampled values in two columns")
    parser.add_argument("--left", required=True, help="table.column")
    parser.add_argument("--right", required=True, help="table.column")
    parser.add_argument("--sample", type=int, default=1000)
    args = parser.parse_args()
    base = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
    if not base or not key:
        print("SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required", file=sys.stderr)
        return 2
    lt, lc = args.left.split(".", 1)
    rt, rc = args.right.split(".", 1)
    left = fetch_values(base, key, lt, lc, args.sample)
    right = fetch_values(base, key, rt, rc, args.sample)
    both = left & right
    print(json.dumps({
        "left": {"table": lt, "column": lc, "sampled": len(left)},
        "right": {"table": rt, "column": rc, "sampled": len(right)},
        "overlap_count": len(both),
        "overlap_examples": sorted(both, key=str)[:10],
    }, ensure_ascii=False))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
