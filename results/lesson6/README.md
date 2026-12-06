# Lesson 6 Evidence Files

Sanitized experiment outputs for Lesson 6 (Messy CSV ER reconstruction).

- `scores.json`: Combined scoring summary for Lesson 6 CSV runs (`B1`, `B2`, `B3`, `C1`, `C2`) and Lesson 5 DB runs rescored under the Lesson 6 rule (`order_hdr.current_state -> order_status.status` excluded).
- `B1/` .. `C2/`: Per-run `score.json` and `relations.json`.
- `dirt-reporting.json`, `dirt-reporting.md`: 9 mess types × 5 runs noticed/fixed/reported matrix (`35/45` reported).
- `confidence-summary.json`: Confidence-vs-correctness summary (`214` scored lines: `210` high, `4` medium, `0` low; `14` extra lines: `12` high, `2` medium).
- `verify_solvable.json`, `verify_detail_breakdown.json`: Pre-run normalization verification across all 40 ground-truth relations.
- `prompts.md`: Verbatim task prompts given to the creator AI (`B1`–`B3` CSV-only vs `C1`–`C2` with the old design document).
- `task-README.md`: Verbatim `README.md` placed in the creator repository specifying the required `er.html` and `relations.json` format.
- `legacy-design-doc/`: Verbatim old design document (`item-definition.md`, covering 28 of 32 files) provided to `C1` and `C2`.
