-- owner_id を入れるトリガーより先に所有者チェックが走っても、ログイン中のユーザーで判定する。

create or replace function public.quotes_contact_matches_customer()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.contact_id is not null and not exists (
    select 1
    from public.contacts
    where id = new.contact_id
      and customer_id = new.customer_id
      and owner_id is not distinct from coalesce(new.owner_id, auth.uid())
  ) then
    raise exception '担当者がこの取引先に属していません';
  end if;
  return new;
end;
$$;

create or replace function public.quote_items_product_matches_owner()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.product_id is not null and not exists (
    select 1
    from public.products
    where id = new.product_id
      and owner_id is not distinct from coalesce(new.owner_id, auth.uid())
  ) then
    raise exception '商品が見つかりません';
  end if;
  return new;
end;
$$;
