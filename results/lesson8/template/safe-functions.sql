create sequence if not exists public.incoming_number_seq start 1004;

create or replace function public.adjust_stock(p_product_id integer, p_delta integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
begin
  update public.products
  set stock = stock + p_delta
  where id = p_product_id
  returning stock into v_stock;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  return jsonb_build_object('ok', true, 'product_id', p_product_id, 'stock', v_stock);
end;
$$;

create or replace function public.register_incoming(p_product_id integer, p_quantity integer, p_received_date date)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
  v_number text;
  v_id bigint;
begin
  v_number := 'IN-' || nextval('public.incoming_number_seq')::text;

  insert into public.incoming (incoming_number, product_id, quantity, received_date)
  values (v_number, p_product_id, p_quantity, p_received_date)
  returning id into v_id;

  update public.products
  set stock = stock + p_quantity
  where id = p_product_id
  returning stock into v_stock;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  return jsonb_build_object('ok', true, 'incoming_id', v_id, 'incoming_number', v_number, 'stock', v_stock);
end;
$$;

revoke all on function public.adjust_stock(integer, integer) from public, anon;
revoke all on function public.register_incoming(integer, integer, date) from public, anon;
grant execute on function public.adjust_stock(integer, integer) to authenticated;
grant execute on function public.register_incoming(integer, integer, date) to authenticated;
