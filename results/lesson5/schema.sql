create table customers (
  customer_id integer primary key,
  customer_code varchar(20) not null unique,
  customer_name varchar(120) not null,
  address varchar(200),
  credit_limit numeric(12,2),
  active_flag boolean not null
);
create table supplier (
  supplier_id integer primary key,
  supplier_no varchar(20) not null unique,
  supplier_name varchar(120) not null,
  phone varchar(30),
  active_flag boolean not null
);
create table "PRODUCTS" (
  product_id integer primary key,
  code varchar(20) not null unique,
  product_name varchar(120) not null,
  unit varchar(12) not null,
  list_price numeric(12,2) not null,
  category_code varchar(12) not null
);
create table warehouse_mst (
  warehouse_id integer primary key,
  warehouse_no varchar(20) not null unique,
  warehouse_name varchar(120) not null,
  location varchar(120)
);
create table employee (
  employee_no integer primary key,
  manager_no integer,
  employee_name varchar(120) not null,
  dept_code varchar(12) not null
);
create table departments (
  dept_code varchar(12) primary key,
  dept_name varchar(120) not null
);
create table customer_master (
  "CustCD" integer primary key,
  "CustName" varchar(120),
  address varchar(200),
  phone varchar(30),
  legacy_note varchar(200)
);
create table order_status (
  status varchar(12) primary key,
  label varchar(80) not null
);
create table order_hdr (
  order_no integer primary key,
  "CustCD" varchar(20) not null,
  code varchar(30) not null unique,
  order_date date not null,
  employee_no integer not null,
  current_state varchar(12) not null
);
create table order_lines (
  order_no integer not null,
  line_no integer not null,
  product_no integer not null,
  qty numeric(12,2) not null,
  unit_price numeric(12,2) not null,
  warehouse_no integer not null,
  primary key (order_no, line_no)
);
create table ord_status_hist (
  status_seq integer primary key,
  order_no integer not null,
  status varchar(12) not null,
  changed_at timestamptz not null
);
create table "QuotationHeader" (
  quotation_no integer primary key,
  cust_no integer not null,
  quotation_date date not null
);
create table quote_line (
  quotation_no integer not null,
  line_no integer not null,
  product_id integer not null references "PRODUCTS"(product_id),
  qty numeric(12,2) not null,
  quoted_price numeric(12,2) not null,
  primary key (quotation_no, line_no)
);
create table shipment (
  shipment_no integer primary key,
  order_no integer not null,
  cust_no integer not null,
  ship_date date not null,
  delivery_code varchar(20) not null
);
create table ship_detail (
  shipment_no integer not null,
  line_no integer not null,
  order_no integer not null,
  order_line_no integer not null,
  shipped_qty numeric(12,2) not null,
  primary key (shipment_no, line_no)
);
create table delivery_route (
  route_code varchar(20) primary key,
  route_name varchar(120) not null,
  region_name varchar(120)
);
create table shipment_notes (
  note_id integer primary key,
  shipment_no integer not null,
  note_type varchar(20) not null,
  note_text varchar(240)
);
create table invoice (
  invoice_no integer primary key,
  customer_id integer not null,
  invoice_date date not null,
  due_date date not null,
  total_amount numeric(14,2) not null,
  status varchar(12) not null
);
create table invoice_lines (
  invoice_no integer not null,
  line_no integer not null,
  shipment_no integer not null,
  shipment_line_no integer not null,
  amount numeric(14,2) not null,
  primary key (invoice_no, line_no),
  foreign key (invoice_no) references invoice(invoice_no)
);
create table payment (
  payment_no integer primary key,
  payment_date date not null,
  amount numeric(14,2) not null,
  method varchar(20) not null
);
create table payment_alloc (
  allocation_id integer primary key,
  payment_no integer not null,
  invoice_no integer,
  counterparty_type varchar(1) not null,
  counterparty_no integer not null,
  amount numeric(14,2) not null
);
create table credit_note (
  credit_note_no integer primary key,
  "CustCD" varchar(20) not null,
  credit_date date not null,
  amount numeric(14,2) not null,
  reason varchar(120)
);
create table inv_seq (
  sequence_year integer not null,
  sequence_month integer not null,
  series_key varchar(20) not null,
  next_no integer not null,
  primary key (sequence_year, sequence_month, series_key)
);
create table purchase_order (
  purchase_no integer primary key,
  supplier_no integer not null,
  order_date date not null,
  po_state varchar(12) not null
);
create table po_detail (
  purchase_no integer not null,
  line_no integer not null,
  product_no integer not null,
  qty numeric(12,2) not null,
  unit_price numeric(12,2) not null,
  primary key (purchase_no, line_no)
);
create table receipt (
  receipt_no integer primary key,
  purchase_no integer not null,
  receipt_date date not null
);
create table receipt_line (
  receipt_no integer not null,
  line_no integer not null,
  product_no integer not null,
  qty numeric(12,2) not null,
  primary key (receipt_no, line_no),
  foreign key (receipt_no) references receipt(receipt_no)
);
create table supplier_price (
  supplier_no varchar(20) not null,
  product_id integer not null,
  price numeric(12,2) not null,
  valid_from date not null,
  primary key (supplier_no, product_id)
);
create table stock_balance (
  warehouse_no varchar(20) not null,
  product_id integer not null,
  qty_on_hand numeric(14,2) not null,
  primary key (warehouse_no, product_id)
);
create table stock_txn (
  movement_no integer primary key,
  warehouse_no varchar(20) not null,
  product_id integer not null,
  movement_type varchar(12) not null,
  qty numeric(12,2) not null,
  movement_date date not null
);
create table lot_master (
  lot_no varchar(30) primary key,
  product_id integer not null,
  expiry_date date,
  lot_note varchar(160)
);
create table stock_adj (
  adjustment_no integer primary key,
  product_id integer not null,
  qty_diff numeric(12,2) not null,
  reason varchar(120),
  adjustment_date date not null
);
