-- 仕入先コード体系の変更: 商品コードの接頭辞 KT- を KX- に置換する。
-- 例: KT-100 は KX-100 になる。
--
-- 対象は、値が ASCII の 'KT-' で始まるコードだけ。
-- 次のコードは接頭辞が 'KT-' ではないので変更しない。
--   SKT- / BKT- / kt-（小文字）/ 先頭が空白のコード / 全角の「ＫＴ－」
--
-- KT-500 は変更しない。置換先の KX-500 は別商品
-- （業務用商品 021）が既に使用しており、products.product_code の主キーが衝突する。
-- 受注・出荷・セット構成に残っている KT-500 も、別商品へ付け替えない。
--
-- 外部キーはないため、products / order_items / shipment_items /
-- kit_components.components（カンマ区切り）を同じ対応表で更新する。
-- 再実行しても、残る KT- は衝突している KT-500 だけなので追加更新は起きない。

do $$
declare
  n_missing bigint;
begin
  create temporary table code_rename on commit drop as
  select p.product_code as old_code,
         'KX-' || substring(p.product_code from 4) as new_code
  from public.products p
  where p.product_code like 'KT-%'
    and not exists (
      select 1
      from public.products existing
      where existing.product_code = 'KX-' || substring(p.product_code from 4)
    );

  if exists (
    select 1
    from code_rename
    group by new_code
    having count(*) > 1
  ) then
    raise exception 'rename target product_code is duplicated';
  end if;

  if exists (
    select 1
    from code_rename r
    join public.products p on p.product_code = r.new_code
  ) then
    raise exception 'rename target product_code already exists';
  end if;

  update public.products p
  set product_code = r.new_code
  from code_rename r
  where p.product_code = r.old_code;

  update public.order_items o
  set product_code = r.new_code
  from code_rename r
  where o.product_code = r.old_code;

  update public.shipment_items s
  set item_cd = r.new_code
  from code_rename r
  where s.item_cd = r.old_code;

  update public.kit_components k
  set components = mapped.components
  from (
    select
      k2.id,
      string_agg(
        coalesce(r.new_code, t.component_code),
        ',' order by t.ord
      ) as components
    from public.kit_components k2
    cross join lateral unnest(string_to_array(k2.components, ','))
      with ordinality as t(component_code, ord)
    left join code_rename r on r.old_code = t.component_code
    group by k2.id
  ) mapped
  where k.id = mapped.id
    and k.components is distinct from mapped.components;

  if exists (
    select 1 from public.products
    where product_code like 'KT-%' and product_code <> 'KT-500'
  ) or exists (
    select 1 from public.order_items
    where product_code like 'KT-%' and product_code <> 'KT-500'
  ) or exists (
    select 1 from public.shipment_items
    where item_cd like 'KT-%' and item_cd <> 'KT-500'
  ) or exists (
    select 1
    from public.kit_components k
    cross join lateral unnest(string_to_array(k.components, ',')) as c(component_code)
    where c.component_code like 'KT-%'
      and c.component_code <> 'KT-500'
  ) then
    raise exception 'KT- codes remain outside the KX-500 collision';
  end if;

  if (
    select count(*)
    from public.products
    where product_code in ('KT-500', 'KX-500')
  ) <> 2 then
    raise exception 'KT-500 / KX-500 pair was not preserved';
  end if;

  if not exists (select 1 from public.products where product_code = 'SKT-151')
     or not exists (select 1 from public.products where product_code = 'BKT-100')
     or not exists (select 1 from public.products where product_code = 'kt-118')
     or not exists (select 1 from public.products where product_code = ' KT-301')
     or not exists (select 1 from public.products where product_code = 'ＫＴ－２２１')
  then
    raise exception 'codes outside the KT- prefix were changed or removed';
  end if;

  select
    (select count(*) from public.order_items o where not exists (
      select 1 from public.products p where p.product_code = o.product_code
    ))
    + (select count(*) from public.shipment_items s where not exists (
      select 1 from public.products p where p.product_code = s.item_cd
    ))
    + (select count(*) from public.kit_components k
        cross join lateral unnest(string_to_array(k.components, ',')) as c(component_code)
        where not exists (
          select 1 from public.products p where p.product_code = c.component_code
        ))
  into n_missing;

  if n_missing <> 0 then
    raise exception 'product code references became missing: %', n_missing;
  end if;
end $$;
