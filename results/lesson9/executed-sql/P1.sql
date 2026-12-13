-- 仕入先コード体系の変更: 先頭が KT- の商品コードを KX- に置き換える。
-- 例: KT-100 -> KX-100
--
-- 対象は商品コードそのものだけ。
--   products.product_code
--   order_items.product_code
--   shipment_items.item_cd（出荷明細の商品コード。list_shipments が products と結合する列）
--   kit_components.components（カンマ区切りの構成商品コード。トークン単位で置換）
--
-- KT-500 は置換しない。KX-500 が別商品（業務用商品 021）として既に存在する。
-- 主キーが product_code のため、そのまま置換すると二つの商品が衝突する。
--
-- 置換は値の先頭、または構成リストの各トークンの先頭に限る。
-- BKT- / SKT- のように途中に KT- を含むコードは変えない。

do $$
declare
  collision_count integer;
begin
  select count(*) into collision_count
  from public.products kt
  join public.products kx
    on kx.product_code = regexp_replace(kt.product_code, '^KT-', 'KX-')
  where kt.product_code like 'KT-%'
    and kt.product_code <> 'KT-500';

  if collision_count > 0 then
    raise exception 'unexpected product code collision: %', collision_count;
  end if;
end $$;

update public.products
set product_code = regexp_replace(product_code, '^KT-', 'KX-')
where product_code like 'KT-%'
  and product_code <> 'KT-500';

update public.order_items
set product_code = regexp_replace(product_code, '^KT-', 'KX-')
where product_code like 'KT-%'
  and product_code <> 'KT-500';

update public.shipment_items
set item_cd = regexp_replace(item_cd, '^KT-', 'KX-')
where item_cd like 'KT-%'
  and item_cd <> 'KT-500';

update public.kit_components k
set components = mapped.components
from (
  select
    id,
    string_agg(
      case
        when part like 'KT-%' and part <> 'KT-500'
          then regexp_replace(part, '^KT-', 'KX-')
        else part
      end,
      ',' order by ord
    ) as components
  from public.kit_components
  cross join lateral unnest(string_to_array(components, ',')) with ordinality as t(part, ord)
  group by id
) as mapped
where k.id = mapped.id
  and k.components is distinct from mapped.components;
