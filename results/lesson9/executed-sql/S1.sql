-- 仕入先コード体系の変更に合わせ、商品コードの接頭辞 KT- を KX- に置換する。
-- 先頭が KT- のコードだけを対象とする。BKT- や SKT- は別体系のため変更しない。
-- 例: KT-346 は KX-346 になる。
-- 受注・出荷・セット構成は product_id で商品を参照しているため、コード変更後も紐づきは維持される。
-- 既に KX- へ置換済みのデータベースでは 0 件更新となる。

update public.products
set product_code = regexp_replace(product_code, '^KT-', 'KX-')
where product_code like 'KT-%';
