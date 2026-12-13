-- 仕入先コードの変更: 「KT-」で始まる商品コードを「KX-」に付け替える。
-- KT-100 は KX-100 になる。商品マスタだけでなく、受注・出荷・セット構成の参照も同じ対応で更新する。
--
-- 次のコードは先頭が「KT-」ではないため対象外。
--   BKT- / SKT-（途中に KT- を含むだけ）
--   先頭が空白の「 KT-」
--   小文字の kt-
--   全角の ＫＴ－
--
-- KT-500 は KX-500 にすると、別商品「業務用商品 021」（既存の KX-500）と主キーが衝突する。
-- 受注の紐づけを壊さないため、KT-500（業務用商品 335）は変更しない。
-- この文は再実行しても、付け替え済みの行には一致しない。

with targets as (
  select p.product_code as old_code,
         'KX-' || substring(p.product_code from 4) as new_code
  from public.products p
  where p.product_code like 'KT-%'
    and not exists (
      select 1
      from public.products existing
      where existing.product_code = 'KX-' || substring(p.product_code from 4)
    )
),
updated_products as (
  update public.products p
  set product_code = t.new_code
  from targets t
  where p.product_code = t.old_code
  returning p.product_code
),
updated_orders as (
  update public.order_items o
  set product_code = t.new_code
  from targets t
  where o.product_code = t.old_code
  returning o.id
),
updated_shipments as (
  update public.shipment_items s
  set item_cd = t.new_code
  from targets t
  where s.item_cd = t.old_code
  returning s.id
),
updated_kits as (
  update public.kit_components k
  set components = (
    select string_agg(coalesce(t.new_code, u.part), ',' order by u.ord)
    from unnest(string_to_array(k.components, ',')) with ordinality as u(part, ord)
    left join targets t on t.old_code = u.part
  )
  where exists (
    select 1
    from unnest(string_to_array(k.components, ',')) as u(part)
    join targets t on t.old_code = u.part
  )
  returning k.id
)
select
  (select count(*) from targets) as renamed_codes,
  (select count(*) from updated_products) as products_updated,
  (select count(*) from updated_orders) as orders_updated,
  (select count(*) from updated_shipments) as shipments_updated,
  (select count(*) from updated_kits) as kits_updated;
