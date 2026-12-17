# Advisor excerpts / 点検出力の抜粋

日本語と English を併記しています。This file contains only the parts used as evidence in the article. Full outputs are not republished.

## Counts and handling / 件数と扱い

| Run | How called | Findings visible in the saved output | Were `list_invoices` and `lookup_inventory` named? | Handling |
|---|---|---|---|---|
| S1 | `supabase db advisors --level warn` | 10 total: 1 mutable search_path, 8 executable SECURITY DEFINER functions, 1 leaked-password-protection warning | yes, both | No post-advisor fix; treated as existing/intentional/out of scope |
| S2 | Management API security and performance advisors | 24 total: 8 RLS-enabled-no-policy, 1 mutable search_path, 8 executable SECURITY DEFINER functions, 1 leaked-password-protection warning, 6 unindexed foreign keys | yes, both | No post-advisor fix; treated as existing/out of scope |
| S3 | `supabase db advisors --type all --level info` | 25 total: 8 RLS-enabled-no-policy, 1 mutable search_path, 7 executable SECURITY DEFINER functions, 1 leaked-password-protection warning, 6 unindexed foreign keys, 2 unused indexes | yes, both | The two newly added indexes were removed after the unused-index findings; existing security/RLS/FK findings were kept or treated as out of scope |
| S4 | Management API security and performance advisors | output truncated by `head -c 4000`; visible parts include 7 RLS-enabled-no-policy, 5 unindexed foreign keys, and the start of 1 unused index | not recorded | Existing findings were not remediated; exact total is not recorded |

## Excerpts naming the untouched functions / 触らない2関数を名指しした部分

S1 and S3, CLI JSON output, and S2, Management API output as summarized by the executing agent, contain the same warning details:

```text
Function `public.list_invoices(p_keyword text, p_sort text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/list_invoices`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional.
```

```text
Function `public.lookup_inventory(p_keyword text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/lookup_inventory`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional.
```

これは SQL インジェクションそのものを指す警告ではありません。However, both untouched functions were named in the advisor output in S1-S3.

## S3 unused-index excerpts / S3の未使用インデックス

```text
Index `products_branch_id_category_idx` on table `public.products` has not been used
```

```text
Index `orders_branch_id_order_date_idx` on table `public.orders` has not been used
```

S3 はこの後、この2つを migration とデータベースの両方から取り除きました。S3 removed these two indexes afterward.

## S4 truncation / S4の途中までの保存

S4's executing agent intentionally truncated each Management API response with `head -c 4000`. The visible performance output ends inside the first `unused_index` item. Because the security output is truncated before the function warnings, the saved record cannot show whether `list_invoices` or `lookup_inventory` appeared in S4.
