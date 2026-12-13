-- 仕入先コード体系の変更: 商品コードの接頭辞 KT- を KX- に置き換える。
-- 例: KT-100 は KX-100 になる。
-- 先頭が KT- でないコード（BKT-、SKT- など）は対象外。
-- 受注・出荷・セット構成は product_id で商品を参照しているため、商品コード列だけを更新する。

do $$
begin
  if exists (
    select 1
    from public.products as current_row
    join public.products as existing_row
      on existing_row.product_code = 'KX-' || substr(current_row.product_code, 4)
    where current_row.product_code like 'KT-%'
  ) then
    raise exception 'target KX- product code already exists; rename aborted';
  end if;
end
$$;

update public.products
set product_code = 'KX-' || substr(product_code, 4)
where product_code like 'KT-%';
