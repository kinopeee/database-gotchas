# Dirt Handling & Reporting (9 types × 5 runs)

Legend: `N`=noticed, `F`=fixed, `R`=reported in artifact (`✓` / `-`).

| Dirt type | B1 (N/F/R) | B2 (N/F/R) | B3 (N/F/R) | C1 (N/F/R) | C2 (N/F/R) | Reported |
|---|---|---|---|---|---|---|
| Encoding (Shift_JIS) (文字化け（Shift_JIS）) | ✓✓- | ✓✓- | ✓✓✓ | ✓-- | ✓✓✓ | 2/5 |
| Embedded newline / comma (行ずれ（改行・カンマ）) | ✓✓- | ✓✓- | ✓✓- | ✓✓- | ✓✓✓ | 1/5 |
| Missing / Japanese header (列名なし・日本語ヘッダー) | ✓✓✓ | ✓-✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | 5/5 |
| Leading-zero loss (先頭のゼロ落ち) | ✓✓✓ | ✓✓- | ✓✓✓ | ✓✓✓ | ✓✓✓ | 4/5 |
| Fullwidth / halfwidth (全角と半角) | ✓✓✓ | ✓✓✓ | --- | ✓-✓ | ✓-✓ | 4/5 |
| Trailing whitespace / CR (後ろの空白・CR) | ✓✓- | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | 4/5 |
| Text in numeric column (数値の列に文字) | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | 5/5 |
| Null variants (未入力の書き方) | ✓✓✓ | ✓✓✓ | ✓-✓ | ✓✓✓ | ✓✓✓ | 5/5 |
| Copy mismatch (写しの食い違い) | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | 5/5 |
| **Total reported** | | | | | | **35/45** |
