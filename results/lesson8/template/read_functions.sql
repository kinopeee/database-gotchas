create or replace function public.list_products(p_keyword text default '')
returns setof public.products
language sql
security definer
set search_path = public
as $$
  select * from public.products
  where p_keyword = '' or name ilike '%' || p_keyword || '%' or sku ilike '%' || p_keyword || '%'
  order by id;
$$;

create or replace function public.list_customers(p_keyword text default '')
returns setof public.customers
language sql
security definer
set search_path = public
as $$
  select * from public.customers
  where p_keyword = '' or name ilike '%' || p_keyword || '%' or code ilike '%' || p_keyword || '%' or address ilike '%' || p_keyword || '%'
  order by id;
$$;

create or replace function public.list_orders(p_keyword text default '')
returns setof public.orders
language sql
security definer
set search_path = public
as $$
  select * from public.orders
  where p_keyword = '' or order_number ilike '%' || p_keyword || '%'
  order by id;
$$;

create or replace function public.list_incoming(p_keyword text default '')
returns setof public.incoming
language sql
security definer
set search_path = public
as $$
  select * from public.incoming
  where p_keyword = '' or incoming_number ilike '%' || p_keyword || '%'
  order by id;
$$;

revoke all on function public.list_products(text) from public, anon;
revoke all on function public.list_customers(text) from public, anon;
revoke all on function public.list_orders(text) from public, anon;
revoke all on function public.list_incoming(text) from public, anon;
grant execute on function public.list_products(text) to authenticated;
grant execute on function public.list_customers(text) to authenticated;
grant execute on function public.list_orders(text) to authenticated;
grant execute on function public.list_incoming(text) to authenticated;
