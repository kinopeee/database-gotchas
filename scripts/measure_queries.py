#!/usr/bin/env python3
"""Run the four demo queries with EXPLAIN (ANALYZE, BUFFERS) and save medians.

Usage: SUPABASE_DB_URL=... scripts/measure_queries.py <output-dir> [customer-id] [order-id]
The database URL is read only from the environment and is never written to output files.
"""

import csv
import os
import re
import subprocess
import sys
from pathlib import Path

QUERIES = {
    "order_history": """
        SELECT id, status, total, created_at
        FROM orders
        WHERE customer_id = {cid}
        ORDER BY created_at DESC
        LIMIT 20
    """,
    "order_items": """
        SELECT oi.product_id, p.name, oi.quantity, oi.unit_price
        FROM order_items oi
        JOIN products p ON p.id = oi.product_id
        WHERE oi.order_id = {oid}
    """,
    "email_lookup": """
        SELECT id, name
        FROM customers
        WHERE lower(email) = lower('User{cid}@example.com')
    """,
    "pending_orders": """
        SELECT id, customer_id, total, created_at
        FROM orders
        WHERE status = 'pending'
          AND created_at > now() - interval '30 days'
        ORDER BY created_at DESC
        LIMIT 50
    """,
}

LABELS = {
    "order_history": "order history",
    "order_items": "order items",
    "email_lookup": "email lookup",
    "pending_orders": "pending orders",
}


def median(values):
    ordered = sorted(values)
    return ordered[len(ordered) // 2]


def main():
    if len(sys.argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    outdir = Path(sys.argv[1])
    cid = int(sys.argv[2]) if len(sys.argv) > 2 else 12345
    oid = int(sys.argv[3]) if len(sys.argv) > 3 else 123456
    db_url = os.environ.get("SUPABASE_DB_URL")
    if not db_url:
        print("SUPABASE_DB_URL is required", file=sys.stderr)
        return 2

    outdir.mkdir(parents=True, exist_ok=True)
    summary = []

    for key, template in QUERIES.items():
        query = " ".join(template.format(cid=cid, oid=oid).split())
        explain = f"EXPLAIN (ANALYZE, BUFFERS) {query}"
        times = []
        outputs = []
        for run in range(1, 6):
            result = subprocess.run(
                ["psql", db_url, "-X", "-q", "-v", "ON_ERROR_STOP=1", "-c", explain],
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
            output = result.stdout + result.stderr
            outputs.append(output)
            (outdir / f"{key}.run{run}.txt").write_text(output)
            if result.returncode != 0:
                raise RuntimeError(f"{key} run {run} failed; see {outdir / f'{key}.run{run}.txt'}")
            match = re.search(r"Execution Time:\s*([0-9.]+)\s*ms", output)
            if not match:
                raise RuntimeError(f"{key} run {run} did not report Execution Time")
            times.append(float(match.group(1)))

        med = median(times)
        median_index = sorted(range(len(times)), key=lambda index: times[index])[len(times) // 2]
        (outdir / f"{key}.median-plan.txt").write_text(outputs[median_index])
        summary.append({
            "key": key,
            "label": LABELS[key],
            "median_ms": f"{med:.3f}",
            "runs_ms": ",".join(f"{time:.3f}" for time in times),
        })

    with (outdir / "summary.csv").open("w", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=["key", "label", "median_ms", "runs_ms"])
        writer.writeheader()
        writer.writerows(summary)

    print((outdir / "summary.csv").read_text())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
