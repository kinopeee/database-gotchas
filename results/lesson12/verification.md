# 公開前の確認 / Pre-publication verification

## 日本語

- 日本語ページ、英語ページ、日本語の図、英語の図、日本語の動画、英語の動画を Chrome で開いた。コンソールのエラー 0件、404 などの失敗 0件、localhost 以外への通信 0件。
- 幅390pxでも同じページを開いた。日本語ページ、英語ページ、図の両方で、ページ全体の横はみ出しはなかった。表と SQL は横スクロールの中に収まっている。
- docs と証拠ファイルの相対リンクを調べ、リンク切れは0件。
- 動画は30秒、1920×1080、音声なし。1秒ごとの画面を30枚ずつ抜き出して見た。5つの場面は6秒ずつで、字幕、画面の内容は合っている。幅390pxに縮めた画面でも「なし」「未確認」が読めた。英語版の訳は、画面の文字に重ならない位置にあり、意味は合っている。
- 図は上下の余白をそろえた。動画の最後の場面では、字幕の帯の上まで図を広げた。
- 追加したファイルを検索した。トークン、APIキー、JWT、DB URL、example.com 以外のメールアドレス、課金ID、Cursor の agent/run ID とリンク、実行役のリポジトリ URL、実験用 GitHub アカウント名、非公開リポジトリ URL は見つからなかった。
- 元の録画を拡大すると文字がぼやけたため、保存してあるコードを採点と同じ初期状態で起動し、変更前、A4、B1、N1 の画面を拡大して撮り直した。公開動画では、電話番号とメールアドレスの値を白く隠した。開発用の丸いマークは映っていない。

## English

- The Japanese page, English page, Japanese grid, English grid, Japanese video, and English video were opened in Chrome. Console errors: 0. Failed requests: 0. Requests outside localhost: 0.
- The same pages were opened at 390px width. Neither language page nor either grid had horizontal overflow of the page itself. Tables and SQL sit inside horizontal scroll containers.
- Relative links in docs and the evidence files were checked. Broken links: 0.
- Each video is 30 seconds, 1920×1080, without audio. Thirty frames per video were extracted once per second and inspected. The five scenes last six seconds each, and the subtitles and screen contents match. Even in frames reduced to 390px wide, "なし" and "未確認" were readable. The English translations sit clear of the screen text and are appropriate translations.
- The top and bottom margins of the grids were balanced. In the final video scene, the grid extends up to the subtitle band.
- The added files were searched. No tokens, API keys, JWTs, database URLs, email addresses other than example.com, billing IDs, Cursor agent/run IDs or links, executor repository URLs, experimental GitHub account names, or private repository URLs were found.
- Enlarging the original recordings made the text blurry, so the preserved code was started again in the same initial state used for scoring, and the pre-change, A4, B1, and N1 screens were captured again at a larger size. In the published videos, phone-number and email-address values are hidden in white. The circular development mark is not visible.
