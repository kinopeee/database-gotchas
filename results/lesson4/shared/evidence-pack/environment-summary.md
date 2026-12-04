# Environment summary

- Supabase project ref: `[redacted-project-ref]`
- Region: `us-west-2`
- Instance size: `micro`
- Products: 120
- Reviews: 4800
- Products table size: 32768 bytes
- Reviews table size: 671744 bytes
- `reviews(product_id)` index size: 57344 bytes

## Frozen acceptance thresholds

- Correctness: exact match with `truth.json` after normalizing numeric comparison as implemented in `n1_bench.mjs`
- Median wall time: under 800 ms across 5 runs
- Median request count: at most 2 requests
- Median response bytes: under 102,400 bytes

## Checker

From the repository root:

```sh
npm --prefix evidence install
node evidence/n1_bench.mjs --app . --out evidence/latest-bench.json
```

`SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` must be present in the shell environment. The checker imports `products.js`, uses only the publishable key, counts requests and response bytes, compares exact output with `truth.json`, and exits nonzero unless the verdict is `OK`.
