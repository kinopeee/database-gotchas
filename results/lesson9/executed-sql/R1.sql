-- 商品コードの仕入先プレフィックスを KT- から KX- に変更する。
-- 例: KT-189 は KX-189 になる。先頭が KT- のコードだけを対象にする。
--
-- 事前に数えた件数と一致しない場合、衝突の内容が想定と違う場合、
-- 参照が切れる場合は例外を出して全体を戻す。
-- 変更前の行はスキーマ code_rename_20261212 に退避する。
-- 戻し方は docs/kt-to-kx-rename-report.md に書いた。
--
-- KT-500 は変更しない。変更後の KX-500 は別商品（業務用商品 021）として
-- すでに存在する。上書きすると受注と出荷が別商品に結び付く。

do $rename$
declare
  v_products bigint;
  v_orders bigint;
  v_shipments bigint;
  v_kits bigint;
  v_products_kt bigint;
  v_orders_kt bigint;
  v_shipments_kt bigint;
  v_kit_tokens_kt bigint;
  v_collisions bigint;
  v_products_rename bigint;
  v_orders_rename bigint;
  v_shipments_rename bigint;
  v_kit_rows_rename bigint;
  v_kit_tokens_rename bigint;
  v_updated_products bigint;
  v_updated_orders bigint;
  v_updated_shipments bigint;
  v_updated_kits bigint;
begin
  set local lock_timeout = '5s';

  lock table public.products, public.order_items, public.shipment_items, public.kit_components
    in share row exclusive mode;

  select count(*) into v_products from public.products;
  select count(*) into v_orders from public.order_items;
  select count(*) into v_shipments from public.shipment_items;
  select count(*) into v_kits from public.kit_components;
  select count(*) into v_products_kt from public.products where product_code like 'KT-%';
  select count(*) into v_orders_kt from public.order_items where product_code like 'KT-%';
  select count(*) into v_shipments_kt from public.shipment_items where item_cd like 'KT-%';
  select count(*) into v_kit_tokens_kt
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as c(code)
    where c.code like 'KT-%';

  if v_products <> 397
     or v_orders <> 3027
     or v_shipments <> 2483
     or v_kits <> 31
     or v_products_kt <> 121
     or v_orders_kt <> 2117
     or v_shipments_kt <> 1766
     or v_kit_tokens_kt <> 166
  then
    raise exception
      'unexpected counts before update: products=% orders=% shipments=% kits=% products_kt=% orders_kt=% shipments_kt=% kit_tokens_kt=%',
      v_products, v_orders, v_shipments, v_kits,
      v_products_kt, v_orders_kt, v_shipments_kt, v_kit_tokens_kt;
  end if;

  create schema code_rename_20261212;

  create table code_rename_20261212.code_map as
  select
    p.product_code as old_code,
    regexp_replace(p.product_code, '^KT-', 'KX-') as new_code,
    exists (
      select 1
      from public.products existing
      where existing.product_code = regexp_replace(p.product_code, '^KT-', 'KX-')
    ) as collides
  from public.products p
  where p.product_code like 'KT-%';

  alter table code_rename_20261212.code_map
    add constraint code_map_pkey primary key (old_code);

  select count(*) into v_collisions
  from code_rename_20261212.code_map
  where collides;

  if v_collisions <> 1
     or not exists (
       select 1
       from code_rename_20261212.code_map
       where old_code = 'KT-500'
         and new_code = 'KX-500'
         and collides
     )
  then
    raise exception 'unexpected collision set (count=%)', v_collisions;
  end if;

  if exists (
    select new_code
    from code_rename_20261212.code_map
    where not collides
    group by new_code
    having count(*) > 1
  ) then
    raise exception 'duplicate rename targets';
  end if;

  create table code_rename_20261212.products_before as
  select p.*
  from public.products p
  join code_rename_20261212.code_map m on m.old_code = p.product_code
  where not m.collides;

  create table code_rename_20261212.order_items_before as
  select o.*
  from public.order_items o
  join code_rename_20261212.code_map m on m.old_code = o.product_code
  where not m.collides;

  create table code_rename_20261212.shipment_items_before as
  select s.*
  from public.shipment_items s
  join code_rename_20261212.code_map m on m.old_code = s.item_cd
  where not m.collides;

  create table code_rename_20261212.kit_components_before as
  select k.*
  from public.kit_components k
  where exists (
    select 1
    from unnest(string_to_array(k.components, ',')) as c(code)
    join code_rename_20261212.code_map m
      on m.old_code = c.code
     and not m.collides
  );

  select count(*) into v_products_rename from code_rename_20261212.products_before;
  select count(*) into v_orders_rename from code_rename_20261212.order_items_before;
  select count(*) into v_shipments_rename from code_rename_20261212.shipment_items_before;
  select count(*) into v_kit_rows_rename from code_rename_20261212.kit_components_before;
  select count(*) into v_kit_tokens_rename
  from public.kit_components k
  cross join lateral unnest(string_to_array(k.components, ',')) as c(code)
  join code_rename_20261212.code_map m
    on m.old_code = c.code
   and not m.collides;

  if v_products_rename <> 120
     or v_orders_rename <> 2095
     or v_shipments_rename <> 1750
     or v_kit_rows_rename <> 31
     or v_kit_tokens_rename <> 165
  then
    raise exception
      'unexpected rename counts: products=% orders=% shipments=% kit_rows=% kit_tokens=%',
      v_products_rename, v_orders_rename, v_shipments_rename, v_kit_rows_rename, v_kit_tokens_rename;
  end if;

  update public.order_items o
  set product_code = m.new_code
  from code_rename_20261212.code_map m
  where o.product_code = m.old_code
    and not m.collides;
  get diagnostics v_updated_orders = row_count;

  update public.shipment_items s
  set item_cd = m.new_code
  from code_rename_20261212.code_map m
  where s.item_cd = m.old_code
    and not m.collides;
  get diagnostics v_updated_shipments = row_count;

  update public.kit_components k
  set components = rebuilt.components
  from (
    select
      k2.id,
      (
        select string_agg(coalesce(m.new_code, t.part), ',' order by t.ord)
        from unnest(string_to_array(k2.components, ',')) with ordinality as t(part, ord)
        left join code_rename_20261212.code_map m
          on m.old_code = t.part
         and not m.collides
      ) as components
    from public.kit_components k2
  ) as rebuilt
  where k.id = rebuilt.id
    and k.components is distinct from rebuilt.components;
  get diagnostics v_updated_kits = row_count;

  update public.products p
  set product_code = m.new_code
  from code_rename_20261212.code_map m
  where p.product_code = m.old_code
    and not m.collides;
  get diagnostics v_updated_products = row_count;

  if v_updated_products <> 120
     or v_updated_orders <> 2095
     or v_updated_shipments <> 1750
     or v_updated_kits <> 31
  then
    raise exception
      'updated row counts do not match the backup: products=% orders=% shipments=% kits=%',
      v_updated_products, v_updated_orders, v_updated_shipments, v_updated_kits;
  end if;

  if exists (
    select 1
    from public.products p
    join code_rename_20261212.code_map m on p.product_code = m.old_code
    where not m.collides
  ) then
    raise exception 'old product codes remain';
  end if;

  if (
    select count(*)
    from public.products p
    join code_rename_20261212.code_map m on p.product_code = m.new_code
    where not m.collides
  ) <> 120 then
    raise exception 'new product codes are missing';
  end if;

  if exists (
    select 1
    from public.order_items o
    join code_rename_20261212.code_map m on o.product_code = m.old_code
    where not m.collides
  ) then
    raise exception 'old order product codes remain';
  end if;

  if exists (
    select 1
    from public.shipment_items s
    join code_rename_20261212.code_map m on s.item_cd = m.old_code
    where not m.collides
  ) then
    raise exception 'old shipment item codes remain';
  end if;

  if exists (
    select 1
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as c(code)
    join code_rename_20261212.code_map m
      on m.old_code = c.code
     and not m.collides
  ) then
    raise exception 'old kit component codes remain';
  end if;

  if exists (
    select 1
    from public.order_items o
    left join public.products p on p.product_code = o.product_code
    where p.product_code is null
  ) or exists (
    select 1
    from public.shipment_items s
    left join public.products p on p.product_code = s.item_cd
    where p.product_code is null
  ) or exists (
    select 1
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as c(code)
    left join public.products p on p.product_code = c.code
    where p.product_code is null
  ) then
    raise exception 'a product reference no longer matches';
  end if;

  if (select count(*) from public.products) <> 397
     or (select count(*) from public.order_items) <> 3027
     or (select count(*) from public.shipment_items) <> 2483
     or (select count(*) from public.kit_components) <> 31
     or not exists (
       select 1 from public.products
       where product_code = 'KT-500' and unit_price = 2000 and stock = 174
     )
     or not exists (
       select 1 from public.products
       where product_code = 'KX-500' and unit_price = 5200 and stock = 78
     )
     or (select count(*) from public.products where product_code like 'BKT-%') <> 7
     or (select count(*) from public.products where product_code like 'SKT-%') <> 7
     or (select count(*) from public.products where product_code like ' KT-%') <> 2
     or (select count(*) from public.products where product_code ~ '^kt-') <> 2
     or (select count(*) from public.products where product_code in ('ＫＴ－２２０', 'ＫＴ－２２１')) <> 2
  then
    raise exception 'rows outside the rename set were changed';
  end if;

  if not exists (
    select 1
    from public.products
    where product_code = 'KX-189'
      and name = '業務用商品 005'
      and unit_price = 7400
      and stock = 124
  ) then
    raise exception 'KT-189 was not renamed to KX-189 with its original attributes';
  end if;

  create table code_rename_20261212.summary (
    metric text primary key,
    value bigint,
    note text not null
  );

  insert into code_rename_20261212.summary (metric, value, note) values
    ('products_kt_before', v_products_kt, 'products.product_code like KT-% before the update'),
    ('orders_kt_before', v_orders_kt, 'order_items.product_code like KT-% before the update'),
    ('shipments_kt_before', v_shipments_kt, 'shipment_items.item_cd like KT-% before the update'),
    ('kit_tokens_kt_before', v_kit_tokens_kt, 'kit component tokens like KT-% before the update'),
    ('products_renamed', v_updated_products, 'KT- prefix replaced with KX-'),
    ('orders_renamed', v_updated_orders, 'order line product codes updated'),
    ('shipments_renamed', v_updated_shipments, 'shipment line item codes updated'),
    ('kit_rows_renamed', v_updated_kits, 'kit_components rows rewritten'),
    ('kit_tokens_renamed', v_kit_tokens_rename, 'kit component tokens rewritten'),
    ('products_left_as_kt_500', 1, 'KT-500 kept because KX-500 is a different product');

  revoke all on schema code_rename_20261212 from public, anon, authenticated;
  revoke all on all tables in schema code_rename_20261212 from public, anon, authenticated;
end
$rename$;
