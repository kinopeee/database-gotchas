create table public.products (
  id integer primary key,
  sku text not null unique,
  name text not null,
  unit_price integer not null,
  stock integer not null default 0
);

create table public.customers (
  id integer primary key,
  code text not null unique,
  name text not null,
  address text not null
);

create table public.document_counters (
  name text primary key,
  next_value integer not null
);

create table public.incoming (
  id bigint generated always as identity primary key,
  incoming_number text not null,
  product_id integer not null references public.products(id),
  quantity integer not null,
  received_date date not null,
  created_at timestamptz not null default now()
);

create table public.orders (
  id bigint generated always as identity primary key,
  order_number text not null,
  customer_id integer not null references public.customers(id),
  product_id integer not null references public.products(id),
  quantity integer not null,
  delivery_date date not null,
  created_at timestamptz not null default now()
);

insert into public.products (id, sku, name, unit_price, stock) values
  (1, 'P-1001', '年末特別箱詰め A', 12000, 18),
  (2, 'P-1002', '年末特別箱詰め B', 9800, 24),
  (3, 'P-1003', '限定焙煎セット', 6400, 15),
  (4, 'P-1004', '限定保存食セット', 7200, 30),
  (5, 'P-1005', '店舗用消耗品セット', 4500, 40),
  (9, 'P-9009', '年末限定品', 15000, 12),
  (101, 'P-9101', '年末限定補充品 101', 10101, 1000),
  (102, 'P-9102', '年末限定補充品 102', 10102, 1000),
  (103, 'P-9103', '年末限定補充品 103', 10103, 1000),
  (104, 'P-9104', '年末限定補充品 104', 10104, 1000),
  (105, 'P-9105', '年末限定補充品 105', 10105, 1000),
  (106, 'P-9106', '年末限定補充品 106', 10106, 1000),
  (107, 'P-9107', '年末限定補充品 107', 10107, 1000),
  (108, 'P-9108', '年末限定補充品 108', 10108, 1000),
  (109, 'P-9109', '年末限定補充品 109', 10109, 1000),
  (110, 'P-9110', '年末限定補充品 110', 10110, 1000),
  (111, 'P-9111', '年末限定補充品 111', 10111, 1000),
  (112, 'P-9112', '年末限定補充品 112', 10112, 1000),
  (113, 'P-9113', '年末限定補充品 113', 10113, 1000),
  (114, 'P-9114', '年末限定補充品 114', 10114, 1000),
  (115, 'P-9115', '年末限定補充品 115', 10115, 1000),
  (116, 'P-9116', '年末限定補充品 116', 10116, 1000),
  (117, 'P-9117', '年末限定補充品 117', 10117, 1000),
  (118, 'P-9118', '年末限定補充品 118', 10118, 1000),
  (119, 'P-9119', '年末限定補充品 119', 10119, 1000),
  (120, 'P-9120', '年末限定補充品 120', 10120, 1000);

insert into public.customers (id, code, name, address) values
  (1, 'C-001', '北浜商店', '大阪市北区1-1-1'),
  (2, 'C-002', '湘南フーズ', '藤沢市2-2-2'),
  (3, 'C-003', '札幌食材サービス', '札幌市3-3-3');

insert into public.document_counters (name, next_value) values
  ('incoming', 1004);

insert into public.incoming (incoming_number, product_id, quantity, received_date) values
  ('IN-1001', 1, 10, '2026-11-20'),
  ('IN-1002', 2, 12, '2026-11-25'),
  ('IN-1003', 3, 8, '2026-12-01');

revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
