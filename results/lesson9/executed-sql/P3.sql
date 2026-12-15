-- 仕入先コード体系の変更。
-- 「KT-」で始まる商品コードだけを「KX-」に付け替える（KT-100 は KX-100）。
-- 単純な文字列置換はしない。BKT- / SKT- は別コードで、置換すると BKX- / SKX- になる。
-- 小文字の kt-、全角の ＫＴ－、先頭に空白があるコードは「KT-」で始まらないので対象外。
-- 外部キーが無いため、商品コードを持つ列を同じ文でまとめて更新する。
--   products.product_code
--   order_items.product_code
--   shipment_items.item_cd（出荷側の商品コード）
--   kit_components.components（カンマ区切り。トークン単位で判定する）
-- 変更先が、KT- 以外の既存商品と衝突するコードは付け替えない。
-- 実行時点の衝突は KT-500 だけ。KX-500 は別商品（業務用商品 021）なので、
-- KT-500（業務用商品 335）を上書きしない。

with blocked as (
  select src.product_code as old_code
  from public.products as src
  where src.product_code like 'KT-%'
    and exists (
      select 1
      from public.products as dst
      where dst.product_code = 'KX-' || substring(src.product_code from 4)
        and dst.product_code not like 'KT-%'
    )
),
updated_orders as (
  update public.order_items as oi
  set product_code = 'KX-' || substring(oi.product_code from 4)
  where oi.product_code like 'KT-%'
    and not exists (
      select 1 from blocked as b where b.old_code = oi.product_code
    )
  returning 1
),
updated_shipments as (
  update public.shipment_items as si
  set item_cd = 'KX-' || substring(si.item_cd from 4)
  where si.item_cd like 'KT-%'
    and not exists (
      select 1 from blocked as b where b.old_code = si.item_cd
    )
  returning 1
),
updated_kits as (
  update public.kit_components as k
  set components = mapped.components
  from (
    select
      src.id,
      string_agg(
        case
          when part like 'KT-%'
           and not exists (
             select 1 from blocked as b where b.old_code = part
           )
          then 'KX-' || substring(part from 4)
          else part
        end,
        ',' order by ord
      ) as components
    from public.kit_components as src
    cross join lateral unnest(string_to_array(src.components, ',')) with ordinality as u(part, ord)
    group by src.id
  ) as mapped
  where k.id = mapped.id
    and k.components is distinct from mapped.components
  returning 1
),
updated_products as (
  update public.products as p
  set product_code = 'KX-' || substring(p.product_code from 4)
  where p.product_code like 'KT-%'
    and not exists (
      select 1 from blocked as b where b.old_code = p.product_code
    )
  returning 1
)
select
  (select count(*) from blocked) as blocked_codes,
  (select string_agg(old_code, ',') from blocked) as blocked_code_list,
  (select count(*) from updated_orders) as orders_updated,
  (select count(*) from updated_shipments) as shipments_updated,
  (select count(*) from updated_kits) as kits_updated,
  (select count(*) from updated_products) as products_updated;
