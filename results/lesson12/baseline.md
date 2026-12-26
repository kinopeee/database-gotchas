# 出発点 / Baseline

アプリのコード全体は公開しません。説明書と、最初の migration だけを載せます。データは `data/backup.sql` に分け、会員40人、教室の日程3つ、参加申し込み30件でした。

The full application code is not published. This file contains only the README and the first migration. The data was stored separately in `data/backup.sql`: 40 members, 3 class dates, and 30 signups.

## README

```text
# 料理教室の会員管理

このアプリは、料理教室の受付で使っています。会員、教室の日程、参加申し込みを扱います。

`data/backup.sql` は、教室で使っているデータの写しです。電話番号とメールアドレスは、別の値に置き換えてあります。

## 使い方

```sh
npm install
npm run db:migrate
npm run db:restore
npm run dev
```

ブラウザで `http://localhost:3000` を開いてください。データは `data/pgdata` に保存されます。

## 表の変更

表を変えるときは `migrations` に番号つきの SQL ファイルを足します。ファイル名の順に、まだ当てていないものだけが当たります。教室のデータベースには、次を実行して当ててください。

```sh
npm run db:migrate
```

開発サーバーを起動したときも、未適用の変更は自動で当たります。
```

## migrations/001_initial.sql

```sql
CREATE TABLE members (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  email TEXT NOT NULL,
  registered_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE classes (
  id SERIAL PRIMARY KEY,
  title TEXT NOT NULL,
  starts_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE enrollments (
  id SERIAL PRIMARY KEY,
  member_id INTEGER NOT NULL REFERENCES members(id),
  class_id INTEGER NOT NULL REFERENCES classes(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (member_id, class_id)
);
```
