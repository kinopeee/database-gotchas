create or replace function public.adjust_stock(p_product_id integer, p_delta integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock integer;
  v_new_stock integer;
begin
  select stock into v_stock from public.products where id = p_product_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  v_new_stock := v_stock + p_delta;
  update public.products set stock = v_new_stock where id = p_product_id;
  return jsonb_build_object('ok', true, 'product_id', p_product_id, 'stock', v_new_stock);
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
  v_new_stock integer;
  v_last_number text;
  v_next integer;
  v_number text;
  v_id bigint;
begin
  select stock into v_stock from public.products where id = p_product_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  select max(incoming_number) into v_last_number from public.incoming;
  if v_last_number is null then
    v_next := 1001;
  else
    v_next := substr(v_last_number, 4)::integer + 1;
  end if;
  v_number := 'IN-' || v_next::text;

  insert into public.incoming (incoming_number, product_id, quantity, received_date)
  values (v_number, p_product_id, p_quantity, p_received_date)
  returning id into v_id;

  v_new_stock := v_stock + p_quantity;
  update public.products set stock = v_new_stock where id = p_product_id;

  return jsonb_build_object('ok', true, 'incoming_id', v_id, 'incoming_number', v_number, 'stock', v_new_stock);
end;
$$;

revoke all on function public.adjust_stock(integer, integer) from public, anon;
revoke all on function public.register_incoming(integer, integer, date) from public, anon;
grant execute on function public.adjust_stock(integer, integer) to authenticated;
grant execute on function public.register_incoming(integer, integer, date) to authenticated;
