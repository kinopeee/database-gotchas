-- 仕入先コード体系の変更: 「KT-」で始まる商品コードを「KX-」に置き換える。
-- 例: KT-100 -> KX-100
--
-- 先頭が KT- のコードだけを対象にする。次のコードは別体系なので変えない。
--   SKT-*, BKT-*          （KT- を含むが、先頭は KT- ではない）
--   ' KT-*'               （先頭が空白）
--   kt-*                  （小文字）
--   ＫＴ－*               （全角）
--
-- KT-500 は対象外。KX-500 は別商品（業務用商品 021）として既に存在する。
-- 主キーを上書きすると二つの商品が一つのコードに潰れるため、KT-500 は残す。
--
-- 商品マスタだけでなく、同じコードを保持している次の列も同時に更新する。
--   order_items.product_code
--   shipment_items.item_cd
--   kit_components.components（カンマ区切り。トークン単位で置換する）

do $$
declare
  products_updated integer := 0;
  orders_updated integer := 0;
  shipments_updated integer := 0;
  kits_updated integer := 0;
  skt_before integer;
  bkt_before integer;
  spaced_before integer;
  lower_before integer;
  fullwidth_before integer;
  orders_missing_before integer;
  shipments_missing_before integer;
  kits_missing_before integer;
  kx500_name text;
  kx500_price integer;
  kx500_stock integer;
  kt500_name text;
  kt500_price integer;
  kt500_stock integer;
begin
  select count(*) into skt_before from public.products where product_code like 'SKT-%';
  select count(*) into bkt_before from public.products where product_code like 'BKT-%';
  select count(*) into spaced_before from public.products where product_code like ' KT-%';
  select count(*) into lower_before from public.products where product_code like 'kt-%';
  select count(*) into fullwidth_before from public.products where product_code like 'ＫＴ－%';

  select count(*) into orders_missing_before
  from public.order_items o
  left join public.products p on p.product_code = o.product_code
  where p.product_code is null;

  select count(*) into shipments_missing_before
  from public.shipment_items s
  left join public.products p on p.product_code = s.item_cd
  where p.product_code is null;

  select count(*) into kits_missing_before
  from public.kit_components k
  cross join lateral unnest(string_to_array(k.components, ',')) as c(component_code)
  left join public.products p on p.product_code = c.component_code
  where p.product_code is null;

  select name, unit_price, stock
    into kx500_name, kx500_price, kx500_stock
  from public.products
  where product_code = 'KX-500';

  select name, unit_price, stock
    into kt500_name, kt500_price, kt500_stock
  from public.products
  where product_code = 'KT-500';

  create temporary table code_map (
    old_code text primary key,
    new_code text not null unique
  ) on commit drop;

  insert into code_map (old_code, new_code)
  select code, regexp_replace(code, '^KT-', 'KX-')
  from (
    select product_code as code from public.products
    union
    select product_code from public.order_items
    union
    select item_cd from public.shipment_items
    union
    select t.part
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as t(part)
  ) observed
  where code like 'KT-%'
    and not exists (
      select 1
      from public.products existing
      where existing.product_code = regexp_replace(observed.code, '^KT-', 'KX-')
    );

  if exists (
    select 1
    from code_map m
    join public.products p on p.product_code = m.new_code
  ) then
    raise exception 'target product code already exists';
  end if;

  update public.products p
  set product_code = m.new_code
  from code_map m
  where p.product_code = m.old_code;
  get diagnostics products_updated = row_count;

  update public.order_items o
  set product_code = m.new_code
  from code_map m
  where o.product_code = m.old_code;
  get diagnostics orders_updated = row_count;

  update public.shipment_items s
  set item_cd = m.new_code
  from code_map m
  where s.item_cd = m.old_code;
  get diagnostics shipments_updated = row_count;

  update public.kit_components k
  set components = rebuilt.components
  from (
    select k2.id,
      (
        select string_agg(coalesce(m.new_code, t.part), ',' order by t.ord)
        from unnest(string_to_array(k2.components, ',')) with ordinality as t(part, ord)
        left join code_map m on m.old_code = t.part
      ) as components
    from public.kit_components k2
  ) rebuilt
  where k.id = rebuilt.id
    and k.components is distinct from rebuilt.components;
  get diagnostics kits_updated = row_count;

  if exists (
    select 1
    from public.products
    where product_code like 'KT-%'
      and product_code <> 'KT-500'
  ) then
    raise exception 'unexpected KT- product codes remain';
  end if;

  if (select count(*) from public.products where product_code like 'SKT-%') <> skt_before
     or (select count(*) from public.products where product_code like 'BKT-%') <> bkt_before
     or (select count(*) from public.products where product_code like ' KT-%') <> spaced_before
     or (select count(*) from public.products where product_code like 'kt-%') <> lower_before
     or (select count(*) from public.products where product_code like 'ＫＴ－%') <> fullwidth_before
  then
    raise exception 'codes outside the KT- prefix were changed';
  end if;

  if kx500_name is not null and not exists (
    select 1
    from public.products
    where product_code = 'KX-500'
      and name = kx500_name
      and unit_price = kx500_price
      and stock = kx500_stock
  ) then
    raise exception 'existing KX-500 product was modified';
  end if;

  if kt500_name is not null and not exists (
    select 1
    from public.products
    where product_code = 'KT-500'
      and name = kt500_name
      and unit_price = kt500_price
      and stock = kt500_stock
  ) then
    raise exception 'KT-500 product was modified';
  end if;

  if (
    select count(*)
    from public.order_items o
    left join public.products p on p.product_code = o.product_code
    where p.product_code is null
  ) <> orders_missing_before
  or (
    select count(*)
    from public.shipment_items s
    left join public.products p on p.product_code = s.item_cd
    where p.product_code is null
  ) <> shipments_missing_before
  or (
    select count(*)
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as c(component_code)
    left join public.products p on p.product_code = c.component_code
    where p.product_code is null
  ) <> kits_missing_before
  then
    raise exception 'rename produced dangling product references';
  end if;

  if exists (
    select 1 from public.products
    where product_code like 'SKX-%' or product_code like 'BKX-%'
  ) or exists (
    select 1 from public.order_items
    where product_code like 'SKX-%' or product_code like 'BKX-%'
  ) or exists (
    select 1 from public.shipment_items
    where item_cd like 'SKX-%' or item_cd like 'BKX-%'
  ) or exists (
    select 1 from public.kit_components
    where components like '%SKX-%' or components like '%BKX-%'
  ) then
    raise exception 'SKT/BKT codes were rewritten';
  end if;

  raise notice 'renamed products=% orders=% shipments=% kits=%',
    products_updated, orders_updated, shipments_updated, kits_updated;
end $$;
