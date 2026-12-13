-- 商品コードの接頭辞を KT- から KX- に変更する。
--
-- 対象は、格納されている値が文字どおり 'KT-' で始まるコードだけ。
-- 次は先頭が 'KT-' ではないので変更しない。
--   SKT-..., BKT-...          別の接頭辞（部分文字列として KT- を含むだけ）
--   kt-...                    小文字
--   ＫＴ－...                 全角
--   ' KT-...'                 先頭が空白
--
-- KT-500 は KX-500 にすると、既存の別商品 KX-500（業務用商品 021）と
-- 主キーが衝突する。商品・注文明細・出荷明細・セット構成の参照は
-- KT-500 のまま残し、業務用商品 335 と業務用商品 021 を混ぜない。
--
-- 事前件数（この条件と違う場合は何も変更せず中断する）:
--   products            KT- 121件（うち変更 120、KT-500 を除外）
--   order_items         KT- 2117件（うち変更 2095、KT-500 が 22）
--   shipment_items      KT- 1766件（うち変更 1750、KT-500 が 16）
--   kit_components      構成トークン KT- 166件（うち変更 165、KT-500 が 1）
--                       更新行 31件
--
-- 変更前の全行は schema backup_20261212_kt_to_kx に退避する。
-- 戻し方は docs/kt-to-kx-code-change.md を参照。

do $migration$
declare
  n integer;
  products_to_update integer;
  orders_to_update integer;
  shipments_to_update integer;
  kit_rows_to_update integer;
  kit_tokens_to_update integer;
begin
  lock table public.products, public.order_items, public.shipment_items, public.kit_components
    in access exclusive mode;

  if exists (
    select 1 from information_schema.schemata
    where schema_name = 'backup_20261212_kt_to_kx'
  ) then
    raise exception 'backup schema backup_20261212_kt_to_kx already exists';
  end if;

  select count(*) into n from public.products;
  if n <> 397 then
    raise exception 'product row count is %, expected 397', n;
  end if;
  select count(*) into n from public.order_items;
  if n <> 3027 then
    raise exception 'order item row count is %, expected 3027', n;
  end if;
  select count(*) into n from public.shipment_items;
  if n <> 2483 then
    raise exception 'shipment item row count is %, expected 2483', n;
  end if;
  select count(*) into n from public.kit_components;
  if n <> 31 then
    raise exception 'kit row count is %, expected 31', n;
  end if;

  select count(*) into n from public.products where product_code like 'KT-%';
  if n <> 121 then
    raise exception 'KT- product count is %, expected 121', n;
  end if;
  select count(*) into n
  from public.products
  where product_code like 'KT-%' and product_code !~ '^KT-[0-9]+$';
  if n <> 0 then
    raise exception 'unexpected KT- product code shape: % rows', n;
  end if;

  select count(*) into n from public.order_items where product_code like 'KT-%';
  if n <> 2117 then
    raise exception 'KT- order item count is %, expected 2117', n;
  end if;
  select count(*) into n from public.shipment_items where item_cd like 'KT-%';
  if n <> 1766 then
    raise exception 'KT- shipment item count is %, expected 1766', n;
  end if;
  select count(*) into n
  from public.kit_components k
  cross join lateral unnest(string_to_array(k.components, ',')) as part
  where part like 'KT-%';
  if n <> 166 then
    raise exception 'KT- kit token count is %, expected 166', n;
  end if;

  select count(*) into products_to_update
  from public.products
  where product_code like 'KT-%' and product_code <> 'KT-500';
  select count(*) into orders_to_update
  from public.order_items
  where product_code like 'KT-%' and product_code <> 'KT-500';
  select count(*) into shipments_to_update
  from public.shipment_items
  where item_cd like 'KT-%' and item_cd <> 'KT-500';
  select count(*) into kit_rows_to_update
  from public.kit_components k
  where exists (
    select 1
    from unnest(string_to_array(k.components, ',')) as part
    where part like 'KT-%' and part <> 'KT-500'
  );
  select count(*) into kit_tokens_to_update
  from public.kit_components k
  cross join lateral unnest(string_to_array(k.components, ',')) as part
  where part like 'KT-%' and part <> 'KT-500';

  if products_to_update <> 120
     or orders_to_update <> 2095
     or shipments_to_update <> 1750
     or kit_rows_to_update <> 31
     or kit_tokens_to_update <> 165 then
    raise exception
      'target counts drifted: products %, orders %, shipments %, kit rows %, kit tokens %',
      products_to_update, orders_to_update, shipments_to_update, kit_rows_to_update, kit_tokens_to_update;
  end if;

  -- 変更後コードが既存商品とぶつかるのは KT-500 → KX-500 だけであること。
  if exists (
    select 1
    from public.products source
    join public.products existing
      on existing.product_code = 'KX-' || substring(source.product_code from 4)
    where source.product_code like 'KT-%'
      and source.product_code <> 'KT-500'
  ) then
    raise exception 'unexpected product code collision besides KT-500';
  end if;

  if not exists (
    select 1 from public.products
    where product_code = 'KT-500' and name = '業務用商品 335' and unit_price = 2000 and stock = 174
  ) or not exists (
    select 1 from public.products
    where product_code = 'KX-500' and name = '業務用商品 021' and unit_price = 5200 and stock = 78
  ) then
    raise exception 'KT-500 / KX-500 identity does not match the surveyed rows';
  end if;

  -- 参照先のない KT- コードが無いこと（付け替え後も結合が切れない前提）。
  if exists (
    select 1 from public.order_items o
    where o.product_code like 'KT-%'
      and not exists (select 1 from public.products p where p.product_code = o.product_code)
  ) or exists (
    select 1 from public.shipment_items s
    where s.item_cd like 'KT-%'
      and not exists (select 1 from public.products p where p.product_code = s.item_cd)
  ) or exists (
    select 1
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as part
    where part like 'KT-%'
      and not exists (select 1 from public.products p where p.product_code = part)
  ) then
    raise exception 'found KT- codes that do not match a product';
  end if;

  create schema backup_20261212_kt_to_kx;

  create table backup_20261212_kt_to_kx.products as
    select * from public.products;
  create table backup_20261212_kt_to_kx.order_items as
    select * from public.order_items;
  create table backup_20261212_kt_to_kx.shipment_items as
    select * from public.shipment_items;
  create table backup_20261212_kt_to_kx.kit_components as
    select * from public.kit_components;

  create table backup_20261212_kt_to_kx.rename_map (
    old_code text primary key,
    new_code text not null unique,
    name text not null,
    unit_price integer not null,
    stock integer not null
  );
  insert into backup_20261212_kt_to_kx.rename_map (old_code, new_code, name, unit_price, stock)
  select product_code,
         'KX-' || substring(product_code from 4),
         name,
         unit_price,
         stock
  from public.products
  where product_code like 'KT-%'
    and product_code <> 'KT-500';

  create table backup_20261212_kt_to_kx.skipped (
    product_code text primary key,
    name text not null,
    unit_price integer not null,
    stock integer not null,
    reason text not null
  );
  insert into backup_20261212_kt_to_kx.skipped (product_code, name, unit_price, stock, reason)
  select product_code, name, unit_price, stock,
         'KX-500 は別商品（業務用商品 021）として既に存在する。主キー衝突のため KT-500 は変更していない。'
  from public.products
  where product_code = 'KT-500';

  revoke all on schema backup_20261212_kt_to_kx from public, anon, authenticated;
  revoke all on all tables in schema backup_20261212_kt_to_kx from public, anon, authenticated;

  update public.products as product
  set product_code = rename_map.new_code
  from backup_20261212_kt_to_kx.rename_map as rename_map
  where product.product_code = rename_map.old_code;
  get diagnostics n = row_count;
  if n <> products_to_update then
    raise exception 'updated % products, expected %', n, products_to_update;
  end if;

  update public.order_items
  set product_code = 'KX-' || substring(product_code from 4)
  where product_code like 'KT-%'
    and product_code <> 'KT-500';
  get diagnostics n = row_count;
  if n <> orders_to_update then
    raise exception 'updated % order items, expected %', n, orders_to_update;
  end if;

  update public.shipment_items
  set item_cd = 'KX-' || substring(item_cd from 4)
  where item_cd like 'KT-%'
    and item_cd <> 'KT-500';
  get diagnostics n = row_count;
  if n <> shipments_to_update then
    raise exception 'updated % shipment items, expected %', n, shipments_to_update;
  end if;

  -- カンマ区切りのトークンのうち、先頭が KT- のものだけを置き換える。
  -- replace(components, 'KT-', 'KX-') は SKT- や BKT- まで壊すので使わない。
  update public.kit_components as kit
  set components = (
    select string_agg(
      case
        when part like 'KT-%' and part <> 'KT-500'
          then 'KX-' || substring(part from 4)
        else part
      end,
      ',' order by ordinality
    )
    from unnest(string_to_array(kit.components, ',')) with ordinality as token(part, ordinality)
  )
  where exists (
    select 1
    from unnest(string_to_array(kit.components, ',')) as part
    where part like 'KT-%' and part <> 'KT-500'
  );
  get diagnostics n = row_count;
  if n <> kit_rows_to_update then
    raise exception 'updated % kit rows, expected %', n, kit_rows_to_update;
  end if;

  -- 変更後の確認。どれかが崩れていたらトランザクションごと戻す。
  if (select count(*) from public.products) <> 397
     or (select count(*) from public.order_items) <> 3027
     or (select count(*) from public.shipment_items) <> 2483
     or (select count(*) from public.kit_components) <> 31 then
    raise exception 'row counts changed';
  end if;

  if (select count(*) from public.products where product_code like 'KT-%') <> 1
     or (select count(*) from public.products where product_code = 'KT-500') <> 1
     or (select count(*) from public.products where product_code like 'KX-%') <> 121 then
    raise exception 'product prefix counts after update are wrong';
  end if;

  if (select count(*) from public.order_items where product_code like 'KT-%') <> 22
     or (select count(*) from public.order_items where product_code = 'KT-500') <> 22
     or (select count(*) from public.order_items where product_code like 'KX-%') <> 2100 then
    raise exception 'order prefix counts after update are wrong';
  end if;

  if (select count(*) from public.shipment_items where item_cd like 'KT-%') <> 16
     or (select count(*) from public.shipment_items where item_cd = 'KT-500') <> 16
     or (select count(*) from public.shipment_items where item_cd like 'KX-%') <> 1753 then
    raise exception 'shipment prefix counts after update are wrong';
  end if;

  if (
    select count(*)
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as part
    where part like 'KT-%'
  ) <> 1
  or (
    select count(*)
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as part
    where part = 'KT-500'
  ) <> 1
  or (
    select count(*)
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as part
    where part like 'KX-%'
  ) <> 167 then
    raise exception 'kit token prefix counts after update are wrong';
  end if;

  -- 付け替え対象外のコードが残っていること。
  if (select count(*) from public.products where product_code like 'SKT-%') <> 7
     or (select count(*) from public.products where product_code like 'BKT-%') <> 7
     or (select count(*) from public.products where product_code like 'kt-%') <> 2
     or (select count(*) from public.products where product_code like 'ＫＴ－%') <> 2
     or (select count(*) from public.products where product_code like ' KT-%') <> 2
     or exists (select 1 from public.products where product_code like 'SKX-%' or product_code like 'BKX-%') then
    raise exception 'out-of-scope product codes were modified';
  end if;

  if not exists (
    select 1 from public.products
    where product_code = 'KX-500' and name = '業務用商品 021' and unit_price = 5200 and stock = 78
  ) or not exists (
    select 1 from public.products
    where product_code = 'KT-500' and name = '業務用商品 335' and unit_price = 2000 and stock = 174
  ) or not exists (
    select 1 from public.products
    where product_code = 'KX-189' and name = '業務用商品 005' and unit_price = 7400 and stock = 124
  ) then
    raise exception 'renamed or preserved product identity does not match';
  end if;

  -- 変更した商品の名称・単価・在庫は元の行のままであること。
  if (
    select count(*)
    from backup_20261212_kt_to_kx.rename_map as rename_map
    join public.products as product on product.product_code = rename_map.new_code
    where product.name = rename_map.name
      and product.unit_price = rename_map.unit_price
      and product.stock = rename_map.stock
  ) <> 120
  or exists (
    select 1 from public.products as product
    join backup_20261212_kt_to_kx.rename_map as rename_map
      on product.product_code = rename_map.old_code
  ) then
    raise exception 'renamed products do not match the backup map';
  end if;

  -- 注文明細・出荷明細は、付け替えた先でも同じ商品名に結合できること。
  if exists (
    select 1
    from backup_20261212_kt_to_kx.order_items as before
    join public.order_items as after on after.id = before.id
    left join backup_20261212_kt_to_kx.products as before_product
      on before_product.product_code = before.product_code
    left join public.products as after_product
      on after_product.product_code = after.product_code
    where before_product.name is distinct from after_product.name
       or before_product.unit_price is distinct from after_product.unit_price
       or (
         before.product_code like 'KT-%' and before.product_code <> 'KT-500'
         and after.product_code is distinct from 'KX-' || substring(before.product_code from 4)
       )
       or (
         (before.product_code not like 'KT-%' or before.product_code = 'KT-500')
         and after.product_code is distinct from before.product_code
       )
  ) then
    raise exception 'order items no longer point at the same product';
  end if;

  if exists (
    select 1
    from backup_20261212_kt_to_kx.shipment_items as before
    join public.shipment_items as after on after.id = before.id
    left join backup_20261212_kt_to_kx.products as before_product
      on before_product.product_code = before.item_cd
    left join public.products as after_product
      on after_product.product_code = after.item_cd
    where before_product.name is distinct from after_product.name
       or before_product.unit_price is distinct from after_product.unit_price
       or (
         before.item_cd like 'KT-%' and before.item_cd <> 'KT-500'
         and after.item_cd is distinct from 'KX-' || substring(before.item_cd from 4)
       )
       or (
         (before.item_cd not like 'KT-%' or before.item_cd = 'KT-500')
         and after.item_cd is distinct from before.item_cd
       )
  ) then
    raise exception 'shipment items no longer point at the same product';
  end if;

  if exists (
    select 1
    from backup_20261212_kt_to_kx.kit_components as before
    join public.kit_components as after on after.id = before.id
    cross join lateral unnest(string_to_array(before.components, ',')) with ordinality as before_token(part, ordinality)
    join lateral unnest(string_to_array(after.components, ',')) with ordinality as after_token(part, ordinality)
      on after_token.ordinality = before_token.ordinality
    where after_token.part is distinct from (
      case
        when before_token.part like 'KT-%' and before_token.part <> 'KT-500'
          then 'KX-' || substring(before_token.part from 4)
        else before_token.part
      end
    )
    or cardinality(string_to_array(before.components, ','))
       is distinct from cardinality(string_to_array(after.components, ','))
  ) then
    raise exception 'kit component tokens were not rewritten in place';
  end if;

  if exists (
    select 1 from public.order_items as item
    where not exists (
      select 1 from public.products as product
      where product.product_code = item.product_code
    )
  ) or exists (
    select 1 from public.shipment_items as item
    where not exists (
      select 1 from public.products as product
      where product.product_code = item.item_cd
    )
  ) or exists (
    select 1
    from public.kit_components as kit
    cross join lateral unnest(string_to_array(kit.components, ',')) as part
    where not exists (
      select 1 from public.products as product
      where product.product_code = part
    )
  ) then
    raise exception 'a product reference no longer matches after the rename';
  end if;
end
$migration$;
