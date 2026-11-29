-- Database Gotchas demo: schema + sample data for Supabase (Postgres)
-- Intentionally NO secondary indexes (only primary keys), so the workload is slow.
-- Run with psql:  psql "$DATABASE_URL" -f setup.sql
-- Size: about 100k customers, 5k products, 1M orders, 2M order_items (roughly 250MB)

set statement_timeout = 0;

-- guardrails-ignore drop_table: dedicated disposable demo project; setup intentionally recreates empty demo tables
drop table if exists order_items, orders, products, customers cascade;

create table customers (
  id         bigint generated always as identity primary key,
  email      text not null,
  name       text not null,
  country    text not null,
  created_at timestamptz not null
);

create table products (
  id       bigint generated always as identity primary key,
  name     text not null,
  category text not null,
  price    numeric(10,2) not null
);

create table orders (
  id          bigint generated always as identity primary key,
  customer_id bigint not null references customers(id),
  status      text not null,
  total       numeric(12,2) not null,
  created_at  timestamptz not null
);

create table order_items (
  id         bigint generated always as identity primary key,
  order_id   bigint not null references orders(id),
  product_id bigint not null references products(id),
  quantity   int not null,
  unit_price numeric(10,2) not null
);

-- Keep the demo tables out of the public Data API (owner role still has full access)
alter table customers   enable row level security;
alter table products    enable row level security;
alter table orders      enable row level security;
alter table order_items enable row level security;

insert into customers (email, name, country, created_at)
select 'User' || g || '@Example.com',
       'User ' || g,
       (array['JP','US','DE','BR','IN','FR','GB','KR'])[1 + (g % 8)],
       now() - random() * interval '3 years'
from generate_series(1, 100000) g;

insert into products (name, category, price)
select (array['Red','Blue','Green','Black','White','Silver'])[1 + (g % 6)] || ' ' ||
       (array['Widget','Gadget','Sensor','Cable','Adapter','Keyboard','Mouse','Lamp'])[1 + ((g / 6) % 8)] || ' ' || g,
       (array['electronics','home','office','outdoor','toys'])[1 + (g % 5)],
       round((5 + random() * 495)::numeric, 2)
from generate_series(1, 5000) g;

-- status skew: about 2% pending, 3% shipped, 2% cancelled, rest delivered
insert into orders (customer_id, status, total, created_at)
select 1 + floor(random() * 100000)::bigint,
       case when r < 0.02 then 'pending'
            when r < 0.05 then 'shipped'
            when r < 0.07 then 'cancelled'
            else 'delivered' end,
       round((10 + random() * 990)::numeric, 2),
       now() - random() * interval '3 years'
from (select random() as r from generate_series(1, 1000000)) s;

insert into order_items (order_id, product_id, quantity, unit_price)
select 1 + floor(random() * 1000000)::bigint,
       1 + floor(random() * 5000)::bigint,
       1 + floor(random() * 5)::int,
       round((5 + random() * 495)::numeric, 2)
from generate_series(1, 2000000);

analyze customers, products, orders, order_items;
