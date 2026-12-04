# Evidence

The files in this directory describe the intended product-list behavior and the measured baseline. They show where time is spent; they do not prescribe a particular implementation.

Start with:

- `product-list-intent.md` — required behavior
- `waterfall.json` — request timing/order evidence for the median baseline run
- `server-timing.json` — database statement timing collected during the baseline
- `explain-review-lookup.json` — one database execution plan for the per-product review lookup
- `environment-summary.md` — data sizes, environment, checker command, and acceptance thresholds
- `truth.json` — exact expected output rows used by the checker
- `n1_bench.mjs` — checker

The checker reports `OK` only when correctness and the measured thresholds in `environment-summary.md` all pass.
