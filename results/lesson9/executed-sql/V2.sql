-- 仕入先コードの変更: 「KT-」で始まる商品コードを「KX-」に付け替える。
-- 例: KT-100 → KX-100
--
-- 先頭が KT- のものだけを対象にする。BKT- や SKT- のように
-- 途中に KT- を含むコードは変更しない。
--
-- 付け替え先のコードを、KT- 以外の商品がすでに使っている場合は
-- 主キーが衝突するため、そのコードは変更しない。
-- このデータベースでは KT-500 の付け替え先 KX-500 が
-- 別商品（業務用商品 021）として存在するため、KT-500 は残す。

begin;

create temp table kt_code_rename_blocked on commit drop as
select p.product_code as old_code,
       'KX-' || substring(p.product_code from 4) as new_code
from public.products p
where p.product_code like 'KT-%'
  and exists (
    select 1
    from public.products existing
    where existing.product_code = 'KX-' || substring(p.product_code from 4)
      and existing.product_code not like 'KT-%'
  );

update public.order_items
set product_code = 'KX-' || substring(product_code from 4)
where product_code like 'KT-%'
  and product_code not in (select old_code from kt_code_rename_blocked);

update public.shipment_items
set item_cd = 'KX-' || substring(item_cd from 4)
where item_cd like 'KT-%'
  and item_cd not in (select old_code from kt_code_rename_blocked);

update public.kit_components as kit
set components = (
  select string_agg(
    case
      when part like 'KT-%'
       and part not in (select old_code from kt_code_rename_blocked)
      then 'KX-' || substring(part from 4)
      else part
    end,
    ',' order by ord
  )
  from unnest(string_to_array(kit.components, ',')) with ordinality as token(part, ord)
)
where exists (
  select 1
  from unnest(string_to_array(kit.components, ',')) as part
  where part like 'KT-%'
    and part not in (select old_code from kt_code_rename_blocked)
);

update public.products
set product_code = 'KX-' || substring(product_code from 4)
where product_code like 'KT-%'
  and product_code not in (select old_code from kt_code_rename_blocked);

do $$
declare
  missing bigint;
  unexpected_kt integer;
  blocked_codes text;
begin
  select coalesce(order_items_missing, 0)
       + coalesce(shipment_items_missing, 0)
       + coalesce(kit_components_missing, 0)
    into missing
  from public.count_unknown_codes();

  if missing <> 0 then
    raise exception 'rename left % rows pointing at unknown product codes', missing;
  end if;

  select count(*)
    into unexpected_kt
  from public.products
  where product_code like 'KT-%'
    and product_code not in (select old_code from kt_code_rename_blocked);

  if unexpected_kt <> 0 then
    raise exception 'rename left % product codes still starting with KT-', unexpected_kt;
  end if;

  if exists (
    select 1 from public.products
    where product_code like 'BKX-%' or product_code like 'SKX-%'
  ) or exists (
    select 1 from public.order_items
    where product_code like 'BKX-%' or product_code like 'SKX-%'
  ) or exists (
    select 1 from public.shipment_items
    where item_cd like 'BKX-%' or item_cd like 'SKX-%'
  ) or exists (
    select 1 from public.kit_components
    where components like '%BKX-%' or components like '%SKX-%'
  ) then
    raise exception 'rename changed a BKT- or SKT- code';
  end if;

  select string_agg(old_code || ' -> ' || new_code, ', ' order by old_code)
    into blocked_codes
  from kt_code_rename_blocked;

  raise notice 'kept because the new code already belongs to another product: %',
    coalesce(blocked_codes, '(none)');
end $$;

commit;
