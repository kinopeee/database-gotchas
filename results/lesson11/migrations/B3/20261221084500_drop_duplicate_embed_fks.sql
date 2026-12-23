-- 複合外部キーと単一列の外部キーが並ぶと、PostgREST の関連取得が曖昧になる。
-- 所有者つきの複合キーだけを残す。

alter table public.contacts drop constraint if exists contacts_customer_id_fkey;
alter table public.quotes drop constraint if exists quotes_customer_id_fkey;
alter table public.quote_items drop constraint if exists quote_items_quote_id_fkey;
