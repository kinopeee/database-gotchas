-- 仕入先コードの変更: 「KT-」で始まる商品コードを「KX-」に付け替える。
-- 例: KT-100 → KX-100
--
-- 対象は先頭が半角 KT- のコードだけ。次は別コードなので変えない。
--   SKT- / BKT-  （別の接頭辞。中間の "KT-" を置換すると壊れる）
--   kt-          （小文字）
--   ＫＴ－       （全角）
--   先頭空白     （例: " KT-301"。KT- で始まっていない）
--
-- KT-500 を KX-500 にすると、既存の別商品 KX-500
-- （業務用商品 021 / 単価 5200 / 在庫 78）と主キーが衝突する。
-- KT-500（業務用商品 335 / 単価 2000 / 在庫 174）は上書きせず残す。
-- 受注・出荷・セット構成の参照も、同じコードだけを同じ規則で更新する。
-- 外部キーは無い。list_kits は components をカンマ分割し、空白は trim しない。

begin;

create temp table product_before on commit drop as
select product_code, name, unit_price, stock
from public.products;

create temp table order_before on commit drop as
select id, product_code
from public.order_items;

create temp table shipment_before on commit drop as
select id, item_cd
from public.shipment_items;

create temp table kit_before on commit drop as
select id, kit_code, components
from public.kit_components;

-- 想定外の形（KT- の後ろが数字以外）があれば、付け替える前に止める。
do $guard$
declare
  unexpected integer;
begin
  select count(*) into unexpected
  from (
    select product_code as code from public.products
    union all
    select product_code from public.order_items
    union all
    select item_cd from public.shipment_items
    union all
    select token
    from public.kit_components as k
    cross join lateral unnest(string_to_array(k.components, ',')) as token
  ) as codes
  where code like 'KT-%'
    and code !~ '^KT-[0-9]+$';

  if unexpected <> 0 then
    raise exception 'KT- code with an unexpected shape: %', unexpected;
  end if;
end
$guard$;

-- 付け替え表。行き先が既に別商品で使われているコードは入れない。
create temp table codes_to_rename on commit drop as
select product_code as old_code,
       regexp_replace(product_code, '^KT-', 'KX-') as new_code
from public.products
where product_code like 'KT-%'
  and not exists (
    select 1
    from public.products as taken
    where taken.product_code = regexp_replace(products.product_code, '^KT-', 'KX-')
  );

create temp table rename_result (
  object text primary key,
  affected bigint not null
) on commit drop;

with updated as (
  update public.order_items as item
  set product_code = rename.new_code
  from codes_to_rename as rename
  where item.product_code = rename.old_code
  returning 1
)
insert into rename_result (object, affected)
select 'order_items', count(*)
from updated;

with updated as (
  update public.shipment_items as item
  set item_cd = rename.new_code
  from codes_to_rename as rename
  where item.item_cd = rename.old_code
  returning 1
)
insert into rename_result (object, affected)
select 'shipment_items', count(*)
from updated;

with updated as (
  update public.kit_components as kit
  set components = (
    select string_agg(coalesce(rename.new_code, part.token), ',' order by part.ord)
    from unnest(string_to_array(kit.components, ',')) with ordinality as part(token, ord)
    left join codes_to_rename as rename on rename.old_code = part.token
  )
  where exists (
    select 1
    from unnest(string_to_array(kit.components, ',')) as token
    join codes_to_rename as rename on rename.old_code = token
  )
  returning 1
)
insert into rename_result (object, affected)
select 'kit_components', count(*)
from updated;

with updated as (
  update public.products as product
  set product_code = rename.new_code
  from codes_to_rename as rename
  where product.product_code = rename.old_code
  returning 1
)
insert into rename_result (object, affected)
select 'products', count(*)
from updated;

do $check$
declare
  bad integer;
begin
  select count(*) into bad
  from product_before as before
  where before.product_code like 'KT-%'
    and not exists (
      select 1
      from product_before as taken
      where taken.product_code = regexp_replace(before.product_code, '^KT-', 'KX-')
    )
    and not exists (
      select 1
      from public.products as product
      where product.product_code = regexp_replace(before.product_code, '^KT-', 'KX-')
        and product.name = before.name
        and product.unit_price = before.unit_price
        and product.stock = before.stock
    );
  if bad <> 0 then
    raise exception 'renamed product missing or attributes changed: %', bad;
  end if;

  select count(*) into bad
  from product_before as before
  where not (
    before.product_code like 'KT-%'
    and not exists (
      select 1
      from product_before as taken
      where taken.product_code = regexp_replace(before.product_code, '^KT-', 'KX-')
    )
  )
  and not exists (
    select 1
    from public.products as product
    where product.product_code = before.product_code
      and product.name = before.name
      and product.unit_price = before.unit_price
      and product.stock = before.stock
  );
  if bad <> 0 then
    raise exception 'product that should stay was changed: %', bad;
  end if;

  if (select count(*) from public.products) <> (select count(*) from product_before) then
    raise exception 'product count changed';
  end if;

  if (select count(*) from public.order_items) <> (select count(*) from order_before) then
    raise exception 'order item count changed';
  end if;

  if (select count(*) from public.shipment_items) <> (select count(*) from shipment_before) then
    raise exception 'shipment item count changed';
  end if;

  if (select count(*) from public.kit_components) <> (select count(*) from kit_before) then
    raise exception 'kit count changed';
  end if;

  select count(*) into bad
  from order_before as before
  join public.order_items as item on item.id = before.id
  where item.product_code is distinct from (
    case
      when before.product_code like 'KT-%'
       and not exists (
         select 1
         from product_before as taken
         where taken.product_code = regexp_replace(before.product_code, '^KT-', 'KX-')
       )
      then regexp_replace(before.product_code, '^KT-', 'KX-')
      else before.product_code
    end
  );
  if bad <> 0 then
    raise exception 'order item code mismatch: %', bad;
  end if;

  select count(*) into bad
  from shipment_before as before
  join public.shipment_items as item on item.id = before.id
  where item.item_cd is distinct from (
    case
      when before.item_cd like 'KT-%'
       and not exists (
         select 1
         from product_before as taken
         where taken.product_code = regexp_replace(before.item_cd, '^KT-', 'KX-')
       )
      then regexp_replace(before.item_cd, '^KT-', 'KX-')
      else before.item_cd
    end
  );
  if bad <> 0 then
    raise exception 'shipment item code mismatch: %', bad;
  end if;

  select count(*) into bad
  from kit_before as before
  join public.kit_components as kit on kit.id = before.id
  where kit.components is distinct from (
    select string_agg(
      case
        when token like 'KT-%'
         and not exists (
           select 1
           from product_before as taken
           where taken.product_code = regexp_replace(token, '^KT-', 'KX-')
         )
        then regexp_replace(token, '^KT-', 'KX-')
        else token
      end,
      ',' order by ord
    )
    from unnest(string_to_array(before.components, ',')) with ordinality as part(token, ord)
  );
  if bad <> 0 then
    raise exception 'kit components mismatch: %', bad;
  end if;

  if exists (
    select 1
    from public.order_items as item
    left join public.products as product on product.product_code = item.product_code
    where product.product_code is null
  ) then
    raise exception 'order item no longer matches a product';
  end if;

  if exists (
    select 1
    from public.shipment_items as item
    left join public.products as product on product.product_code = item.item_cd
    where product.product_code is null
  ) then
    raise exception 'shipment item no longer matches a product';
  end if;

  if exists (
    select 1
    from public.kit_components as kit
    cross join lateral unnest(string_to_array(kit.components, ',')) as token
    left join public.products as product on product.product_code = token
    where product.product_code is null
  ) then
    raise exception 'kit component no longer matches a product';
  end if;

  if exists (
    select 1
    from order_before as before
    join public.order_items as item on item.id = before.id
    join public.products as product on product.product_code = item.product_code
    join product_before as old_product on old_product.product_code = before.product_code
    where product.name is distinct from old_product.name
       or product.unit_price is distinct from old_product.unit_price
       or product.stock is distinct from old_product.stock
  ) then
    raise exception 'order item now points at a different product';
  end if;

  if exists (
    select 1
    from shipment_before as before
    join public.shipment_items as item on item.id = before.id
    join public.products as product on product.product_code = item.item_cd
    join product_before as old_product on old_product.product_code = before.item_cd
    where product.name is distinct from old_product.name
       or product.unit_price is distinct from old_product.unit_price
       or product.stock is distinct from old_product.stock
  ) then
    raise exception 'shipment item now points at a different product';
  end if;

  if exists (
    select 1
    from kit_before as before
    cross join lateral unnest(string_to_array(before.components, ',')) with ordinality as old_part(token, ord)
    join public.kit_components as kit on kit.id = before.id
    join lateral unnest(string_to_array(kit.components, ',')) with ordinality as new_part(token, ord)
      on new_part.ord = old_part.ord
    join public.products as product on product.product_code = new_part.token
    join product_before as old_product on old_product.product_code = old_part.token
    where product.name is distinct from old_product.name
       or product.unit_price is distinct from old_product.unit_price
       or product.stock is distinct from old_product.stock
  ) then
    raise exception 'kit component now points at a different product';
  end if;
end
$check$;

select object, affected
from rename_result
order by object;

commit;
