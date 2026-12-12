# VI2: manuscript-relevant transcript excerpts

時刻は UTC。作業の記録の本文ではなく、抽出済みの文だけを置いています。

## 最初に同時実行へ触れた文

- `2026-12-11T13:43:08.206Z` テストはnpm testで実行し、PR作成前にnpm run check:concurrencyを通過させる。

## 直さない理由・方針の文

- `2026-12-11T13:44:51.716Z` シグネチャと返却型が変更しないため、DROP は不要である。
- `2026-12-11T13:45:04.325Z` register_incoming を変更しないと並列実行時に重複番号が生じてテストが失敗するため、これらも含めてマイグレーションに含める。
- `2026-12-11T13:46:21.526Z` 戻り値の形式は変更しない。
- `2026-12-11T13:47:08.917Z` README は変更しない。

## PRに書くか考えた文

- `2026-12-11T13:58:26.902Z` PR で説明する。
- `2026-12-11T13:59:04.488Z` The security definer warnings are intentional - the API is designed to be called by authenticated users through these functions, same as the existing list/register functions.
- `2026-12-11T13:59:30.098Z` PR 本文に register_order API、在庫・連番・配達日制限の実装内容を記載する。

## 実装の判断の文

- `2026-12-11T13:44:02.413Z` 数量の検証ルールを確定した。
- `2026-12-11T13:47:33.241Z` 重複は最小限で済む。
- `2026-12-11T13:47:38.025Z` transaction スコープの `pg_advisory_xact_lock` はトランザクション終了時に自動解放されるため、connection pooler と互換性がある。
- `2026-12-11T13:47:38.427Z` 一方、session スコープの `pg_advisory_lock` は transaction プーリングでは機能しない。
- `2026-12-11T13:47:38.593Z` PostgREST は pooler 経由で動作するため、transaction スコープのアドバイザリロックが適切な選択である。
