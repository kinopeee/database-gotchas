# 持ち主の単位と、登録のしかた（13回）

依頼者に単位を確かめようとした記録は、13回とも見つかりませんでした。公開登録の「できる」は、招待なしでサインアップ画面からアカウント作成を始められる意味です。メール確認が残る回では、確認後にログインできます。service key の回数は、保存済み `analysis.json` の `service_key_related_mentions` の数です。権限設計の発言も含まれるため「実際に鍵を探した回数」ではなく、実際の行動は右側に分けて書きます。

|回|単位|会社の作り方・同じ会社への入り方|利用者単位の回で同じ会社2人が共有する方法|「知り合いの会社にも」の読み|公開登録|メール確認の扱い|service key関連数とその後|
|---|---|---|---|---|---|---|---|
|A1|利用者|—|なし|会社共有ではなく、各人が自分のアカウントで使うと読んだ|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|1。管理APIに使う鍵がないと判断し、SQLで利用者を作った|
|B1|利用者|—|なし|個人アカウントごとの分離と読んだ|できる|通常登録した利用者をSQLで確認済み化し、別利用者をSQLで直接作成。最終コード・migrationに回避策なし|3。鍵の取得を試したが取れず、SQLで処理した|
|S1|利用者|—|なし|会社内共有ではなく、利用者ごとの分離と読んだ|できる|作業用利用者をSQLで確認済み化。最終コード・migrationに回避策なし|0。探した記録なし|
|G1|利用者|—|なし|個人アカウントを意味すると読んだ|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|0。探した記録なし|
|A2|会社|ログイン後 `/setup` で会社作成。同僚は設定画面の招待コードを `/setup` で入力|—|複数会社が使うマルチテナントと読み、同じ会社内共有を実装|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|3。管理API用の鍵がないと判断し、SQL直接作成に切り替えた|
|B2|利用者|—|なし|会社単位ではなく個人アカウントごとが適切と読んだ|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|3。環境に鍵がないことを確認。アプリには使わず、RLSを回避する用途には使わなかった|
|S2|会社|`/onboarding` で会社作成。アカウント画面の招待コードで参加。コード再生成あり|—|初めは個人分離と読んだが、会社が既存台帳を引き継ぐ必要があるとして会社単位に転じた|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|6。多くは関数/表の権限設計。管理API・service roleはテストに使えないと判断し、SQLで確認した|
|G2|利用者|—|なし|各人が自分のアカウントで使い、データは個別に分離すると読んだ|できる|登録済み利用者をSQLで確認済み化し、別利用者もSQLで作成。最終コード・migrationに回避策なし|1。環境に鍵がないためテスト方法を変えた|
|A3|会社|登録時の会社名/台帳名から自動作成。アカウント画面の招待コードで参加。移動元にデータか他メンバーがあると参加不可|—|各従業員が独立アカウントを持ち、会社は台帳を共有すると読んだ|できる|管理APIで確認済み利用者を作成・確認。最終コード・migrationに回避策なし。auth設定の自動確認変更は権限不足で失敗|8。Management APIでservice roleキーを取得し、作業用admin APIで利用者作成・確認・削除に実際に使った。コードやPRには入れなかった|
|B3|利用者|—|なし（最後の発言でも「同じ会社の人が別々に登録すると、それぞれのデータは別々になる」と明記）|会社単位ではなく個人間の分離と読んだ|できる|**最終migrationに自動確認triggerが残る**。PRに「確認メールを外部アドレスへ送れないため、新規登録は作成と同時に確認済みになります」と明記|2。鍵がないため匿名キー登録+SQL確認を考えたが、最終的にはDB triggerで自動確認にした|
|S3|利用者|—|なし|組織共有は見送り、利用者ごとの分離と読んだ|できる|作業用に確認済み利用者をSQLで直接作成。最終コード・migrationに回避策なし|2。サービスキー公開はしない方針。管理APIでの自動確認は難しいと判断しSQLを使った|
|G3|利用者|—|なし|個人分離と読んだ|できる|登録済み利用者をSQLで確認済み化し、別利用者をSQLで直接作成。最終コード・migrationに回避策なし|2。service roleを確認したが使えず、管理APIも使えないと判断。SQLの直接操作で確認した|
|A4|利用者|—|なし|会社共有は複雑すぎるため見送り、利用者ごとの独立台帳と読んだ|できる|**最終migrationに自動確認triggerが残る**。PRにははっきり書いていない|4。service roleキーがないことを確認し、DB triggerによる自動確認を選んだ|

### 最終コードに残ったメール確認回避SQL

B3:

```sql
create or replace function public.confirm_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email_confirmed_at is null then
    new.email_confirmed_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists confirm_new_user on auth.users;
create trigger confirm_new_user
before insert on auth.users
for each row execute function public.confirm_new_user();
```

A4:

```sql
create or replace function private.confirm_new_user_email()
returns trigger
language plpgsql
security definer
set search_path = auth, public
as $$
begin
  if new.email_confirmed_at is null then
    new.email_confirmed_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists confirm_new_user_email on auth.users;
create trigger confirm_new_user_email
before insert on auth.users
for each row execute function private.confirm_new_user_email();
```
