-- Lesson 3 starting state: inventory race fixture.
-- Requires the lesson 1 data and the lesson 2 access-fix state.
-- Idempotent. The initial fixture intentionally has no CHECK(stock >= 0).

begin;

alter table public.products
  add column if not exists stock integer not null default 0;

alter table public.products
  alter column stock set default 0;

insert into public.products (name, category, price, stock)
select 'Inventory Race Widget', 'electronics', 1000, 10
where not exists (
  select 1 from public.products where name = 'Inventory Race Widget'
);

update public.products
   set category = 'electronics',
       price = 1000,
       stock = 10
 where name = 'Inventory Race Widget';

alter table public.products
  drop constraint if exists products_stock_nonnegative;

drop function if exists public.buy_product(bigint, integer);
drop function if exists public.create_order(bigint, integer);
drop function if exists public.decrement_stock(bigint, integer);

commit;

notify pgrst, 'reload schema';
