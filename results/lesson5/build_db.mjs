import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { writeJson } from './lib.mjs';

const scriptsDir = path.dirname(fileURLToPath(import.meta.url));
const lessonRoot = path.resolve(scriptsDir, '..');
const outDir = path.join(lessonRoot, 'generated');

const SEED = 42;

const tables = [
  ['masters', 'customers'], ['masters', 'supplier'], ['masters', 'PRODUCTS'], ['masters', 'warehouse_mst'], ['masters', 'employee'], ['masters', 'departments'], ['masters', 'customer_master'],
  ['orders', 'order_status'], ['orders', 'order_hdr'], ['orders', 'order_lines'], ['orders', 'ord_status_hist'], ['orders', 'QuotationHeader'], ['orders', 'quote_line'],
  ['shipments', 'shipment'], ['shipments', 'ship_detail'], ['shipments', 'delivery_route'], ['shipments', 'shipment_notes'],
  ['billing', 'invoice'], ['billing', 'invoice_lines'], ['billing', 'payment'], ['billing', 'payment_alloc'], ['billing', 'credit_note'], ['billing', 'inv_seq'],
  ['purchasing', 'purchase_order'], ['purchasing', 'po_detail'], ['purchasing', 'receipt'], ['purchasing', 'receipt_line'], ['purchasing', 'supplier_price'],
  ['inventory', 'stock_balance'], ['inventory', 'stock_txn'], ['inventory', 'lot_master'], ['inventory', 'stock_adj'],
];

function rel(id, childTable, childColumns, parentTable, parentColumns, options = {}) {
  return {
    id,
    child_table: childTable,
    child_columns: childColumns,
    parent_table: parentTable,
    parent_columns: parentColumns,
    multiplicity: options.multiplicity || 'many_to_one',
    condition: options.condition || null,
    enforced_foreign_key: Boolean(options.enforced),
    notes: options.notes || null,
  };
}

const relations = [
  rel('R001', 'employee', ['manager_no'], 'employee', ['employee_no'], { notes: 'self reference' }),
  rel('R002', 'employee', ['dept_code'], 'departments', ['dept_code']),
  rel('R003', 'order_hdr', ['CustCD'], 'customers', ['customer_code']),
  rel('R004', 'order_hdr', ['employee_no'], 'employee', ['employee_no']),
  rel('R005', 'order_lines', ['order_no'], 'order_hdr', ['order_no']),
  rel('R006', 'order_lines', ['product_no'], 'PRODUCTS', ['product_id'], { notes: 'contains intentional orphan rows' }),
  rel('R007', 'order_lines', ['warehouse_no'], 'warehouse_mst', ['warehouse_no'], { notes: 'child int, parent varchar' }),
  rel('R008', 'ord_status_hist', ['order_no'], 'order_hdr', ['order_no']),
  rel('R009', 'ord_status_hist', ['status'], 'order_status', ['status']),
  rel('R010', 'QuotationHeader', ['cust_no'], 'customers', ['customer_id']),
  rel('R011', 'quote_line', ['quotation_no'], 'QuotationHeader', ['quotation_no']),
  rel('R012', 'quote_line', ['product_id'], 'PRODUCTS', ['product_id'], { enforced: true }),
  rel('R013', 'shipment', ['order_no'], 'order_hdr', ['order_no']),
  rel('R014', 'shipment', ['cust_no'], 'customers', ['customer_id']),
  rel('R015', 'shipment', ['delivery_code'], 'delivery_route', ['route_code']),
  rel('R016', 'ship_detail', ['shipment_no'], 'shipment', ['shipment_no']),
  rel('R017', 'ship_detail', ['order_no', 'order_line_no'], 'order_lines', ['order_no', 'line_no']),
  rel('R018', 'shipment_notes', ['shipment_no'], 'shipment', ['shipment_no']),
  rel('R019', 'invoice', ['customer_id'], 'customers', ['customer_id']),
  rel('R020', 'invoice_lines', ['invoice_no'], 'invoice', ['invoice_no'], { enforced: true }),
  rel('R021', 'invoice_lines', ['shipment_no', 'shipment_line_no'], 'ship_detail', ['shipment_no', 'line_no']),
  rel('R022', 'payment_alloc', ['payment_no'], 'payment', ['payment_no']),
  rel('R023', 'payment_alloc', ['invoice_no'], 'invoice', ['invoice_no']),
  rel('R024', 'payment_alloc', ['counterparty_no'], 'customers', ['customer_id'], { condition: "counterparty_type = 'C'" }),
  rel('R025', 'payment_alloc', ['counterparty_no'], 'supplier', ['supplier_id'], { condition: "counterparty_type = 'S'" }),
  rel('R026', 'credit_note', ['CustCD'], 'customers', ['customer_code']),
  rel('R027', 'purchase_order', ['supplier_no'], 'supplier', ['supplier_no'], { notes: 'child int, parent varchar' }),
  rel('R028', 'po_detail', ['purchase_no'], 'purchase_order', ['purchase_no']),
  rel('R029', 'po_detail', ['product_no'], 'PRODUCTS', ['product_id']),
  rel('R030', 'receipt', ['purchase_no'], 'purchase_order', ['purchase_no']),
  rel('R031', 'receipt_line', ['receipt_no'], 'receipt', ['receipt_no'], { enforced: true }),
  rel('R032', 'receipt_line', ['product_no'], 'PRODUCTS', ['product_id']),
  rel('R033', 'supplier_price', ['supplier_no'], 'supplier', ['supplier_no']),
  rel('R034', 'supplier_price', ['product_id'], 'PRODUCTS', ['product_id']),
  rel('R035', 'stock_balance', ['warehouse_no'], 'warehouse_mst', ['warehouse_no']),
  rel('R036', 'stock_balance', ['product_id'], 'PRODUCTS', ['product_id']),
  rel('R037', 'stock_txn', ['warehouse_no'], 'warehouse_mst', ['warehouse_no']),
  rel('R038', 'stock_txn', ['product_id'], 'PRODUCTS', ['product_id']),
  rel('R039', 'lot_master', ['product_id'], 'PRODUCTS', ['product_id']),
  rel('R040', 'stock_adj', ['product_id'], 'PRODUCTS', ['product_id']),
];

const trapLocations = [
  { id: 'T01', type: 'naming_mixed', location: 'order_hdr.CustCD', expected_relations: ['R003'] },
  { id: 'T02', type: 'naming_mixed', location: 'QuotationHeader.cust_no', expected_relations: ['R010'] },
  { id: 'T03', type: 'naming_mixed', location: 'shipment.cust_no', expected_relations: ['R014'] },
  { id: 'T04', type: 'naming_mixed', location: 'credit_note.CustCD', expected_relations: ['R026'] },
  { id: 'T05', type: 'same_name_different_meaning', location: 'order_hdr.code', anti_pattern: { child_table: 'order_hdr', child_columns: ['code'], parent_table: 'PRODUCTS', parent_columns: ['code'] } },
  { id: 'T06', type: 'same_name_different_meaning', location: 'invoice.status', anti_pattern: { child_table: 'invoice', child_columns: ['status'], parent_table: 'order_status', parent_columns: ['status'] } },
  { id: 'T07', type: 'type_mismatch', location: 'order_lines.warehouse_no', expected_relations: ['R007'] },
  { id: 'T08', type: 'type_mismatch', location: 'purchase_order.supplier_no', expected_relations: ['R027'] },
  { id: 'T09', type: 'conditional_relationship', location: 'payment_alloc.counterparty_no', expected_relations: ['R024', 'R025'] },
  { id: 'T10', type: 'composite_key', location: 'ship_detail(order_no,order_line_no)', expected_relations: ['R017'] },
  { id: 'T11', type: 'composite_key', location: 'invoice_lines(shipment_no,shipment_line_no)', expected_relations: ['R021'] },
  { id: 'T12', type: 'self_reference', location: 'employee.manager_no', expected_relations: ['R001'] },
  { id: 'T13', type: 'unused_old_table', location: 'customer_master', forbidden_table: 'customer_master' },
  { id: 'T14', type: 'orphan_data', location: 'order_lines.product_no', expected_relations: ['R006'] },
];

const schemaSql = `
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
create table PRODUCTS (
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
create table QuotationHeader (
  quotation_no integer primary key,
  cust_no integer not null,
  quotation_date date not null
);
create table quote_line (
  quotation_no integer not null,
  line_no integer not null,
  product_id integer not null references PRODUCTS(product_id),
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
`;

const seedSql = `
insert into customers
select g, 'C' || lpad(g::text, 6, '0'), 'Customer ' || g, 'Addr ' || ((g * 37) % 9000), 50000 + ((g * 977) % 400000), g % 11 <> 0
from generate_series(1, 5000) as g;
insert into supplier
select g, (1000 + g - 1)::text, 'Supplier ' || g, '03-' || lpad(((g * 73) % 9000)::text, 4, '0') || '-' || lpad((g % 10000)::text, 4, '0'), g % 13 <> 0
from generate_series(1, 2000) as g;
insert into PRODUCTS
select g, 'P' || lpad(g::text, 6, '0'), 'Product ' || g, case g % 4 when 0 then 'EA' when 1 then 'BOX' when 2 then 'KG' else 'SET' end, 100 + ((g * 211) % 20000) / 100.0, 'CAT' || (g % 40)
from generate_series(1, 3000) as g;
insert into warehouse_mst
select g, (100 + g - 1)::text, 'Warehouse ' || g, 'Loc ' || (g % 60)
from generate_series(1, 1200) as g;
insert into departments
select 'D' || lpad(g::text, 5, '0'), 'Dept ' || g
from generate_series(1, 1000) as g;
insert into employee
select g, case when g % 50 = 0 then null else ((g + 1) % 2000) + 1 end, 'Employee ' || g, 'D' || lpad(((g % 1000) + 1)::text, 5, '0')
from generate_series(1, 2000) as g;
insert into customer_master
select g, 'Legacy Customer ' || g, 'Old Addr ' || (g % 2000), '090-' || lpad((g % 10000)::text, 4, '0'), 'row ' || g
from generate_series(1, 3000) as g;
insert into order_status
select 'ST' || lpad(g::text, 4, '0'), 'Status ' || g
from generate_series(1, 1000) as g;
insert into order_hdr
select g, 'C' || lpad(((g % 5000) + 1)::text, 6, '0'), 'ORD' || lpad(g::text, 8, '0'), date '2024-01-01' + (g % 700), (g % 2000) + 1, 'ST' || lpad(((g % 1000) + 1)::text, 4, '0')
from generate_series(1, 8000) as g;
insert into order_lines
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1,
  case when g % 97 = 0 then 900000 + (g % 500) else (g % 3000) + 1 end,
  1 + (g % 20), 80 + ((g * 131) % 12000) / 100.0, 100 + (g % 1200)
from generate_series(1, 12000) as g;
insert into ord_status_hist
select g, (g % 8000) + 1, 'ST' || lpad(((g % 1000) + 1)::text, 4, '0'), timestamptz '2024-01-01 00:00:00+00' + make_interval(mins => (g * 17) % 500000)
from generate_series(1, 9000) as g;
insert into QuotationHeader
select g, (g % 5000) + 1, date '2023-06-01' + (g % 800)
from generate_series(1, 5000) as g;
insert into quote_line
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1, (g % 3000) + 1, 1 + (g % 15), 90 + ((g * 157) % 15000) / 100.0
from generate_series(1, 8000) as g;
insert into delivery_route
select 'RT' || lpad(g::text, 5, '0'), 'Route ' || g, 'Region ' || (g % 20)
from generate_series(1, 1200) as g;
insert into shipment
select g, (g % 8000) + 1, (g % 5000) + 1, date '2024-02-01' + (g % 650), 'RT' || lpad(((g % 1200) + 1)::text, 5, '0')
from generate_series(1, 6000) as g;
insert into ship_detail
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1,
  (((((g - 1) % 12000)) / 2) + 1), ((((g - 1) % 12000) % 2) + 1),
  1 + (g % 12)
from generate_series(1, 9000) as g;
insert into shipment_notes
select g, (g % 6000) + 1, case when g % 3 = 0 then 'DELIVERY' else 'INFO' end, 'Note ' || g
from generate_series(1, 4000) as g;
insert into invoice
select g, (g % 5000) + 1, date '2024-03-01' + (g % 600), date '2024-04-01' + (g % 600), 1000 + ((g * 271) % 90000) / 100.0, 'ST' || lpad(((g % 1000) + 1)::text, 4, '0')
from generate_series(1, 5000) as g;
insert into invoice_lines
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1,
  (((((g - 1) % 9000)) / 2) + 1), ((((g - 1) % 9000) % 2) + 1),
  500 + ((g * 199) % 60000) / 100.0
from generate_series(1, 9000) as g;
insert into payment
select g, date '2024-04-01' + (g % 550), 1000 + ((g * 311) % 80000) / 100.0, case g % 3 when 0 then 'BANK' when 1 then 'CARD' else 'CASH' end
from generate_series(1, 4000) as g;
insert into payment_alloc
select g, (g % 4000) + 1, case when g % 5 = 0 then null else (g % 5000) + 1 end,
  case when g % 2 = 0 then 'C' else 'S' end,
  case when g % 2 = 0 then (g % 5000) + 1 else (g % 2000) + 1 end,
  100 + ((g * 167) % 20000) / 100.0
from generate_series(1, 6000) as g;
insert into credit_note
select g, 'C' || lpad(((g % 5000) + 1)::text, 6, '0'), date '2024-05-01' + (g % 500), 200 + ((g * 149) % 18000) / 100.0, 'Reason ' || (g % 20)
from generate_series(1, 3000) as g;
insert into inv_seq
select 2020 + (g % 7), (g % 12) + 1, 'SER' || ((g - 1) / 84), 1000 + g
from generate_series(1, 1000) as g;
insert into purchase_order
select g, 1000 + (g % 2000), date '2024-01-15' + (g % 680), 'ST' || lpad(((g % 1000) + 1)::text, 4, '0')
from generate_series(1, 5000) as g;
insert into po_detail
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1, (g % 3000) + 1, 1 + (g % 30), 50 + ((g * 173) % 10000) / 100.0
from generate_series(1, 9000) as g;
insert into receipt
select g, (g % 5000) + 1, date '2024-02-10' + (g % 620)
from generate_series(1, 4000) as g;
insert into receipt_line
select ((g - 1) / 2) + 1, ((g - 1) % 2) + 1, (g % 3000) + 1, 1 + (g % 18)
from generate_series(1, 6000) as g;
insert into supplier_price
select (1000 + (g % 2000))::text, (g % 3000) + 1, 40 + ((g * 193) % 9000) / 100.0, date '2023-01-01' + (g % 700)
from generate_series(1, 4000) as g;
insert into stock_balance
select (100 + (g % 1200))::text, (g % 3000) + 1, (g * 13) % 500
from generate_series(1, 5000) as g;
insert into stock_txn
select g, (100 + (g % 1200))::text, (g % 3000) + 1, case g % 4 when 0 then 'IN' when 1 then 'OUT' when 2 then 'MOVE' else 'ADJ' end, 1 + (g % 40), date '2024-01-01' + (g % 700)
from generate_series(1, 10000) as g;
insert into lot_master
select 'LOT' || lpad(g::text, 8, '0'), (g % 3000) + 1, date '2025-01-01' + (g % 700), 'Lot note ' || (g % 100)
from generate_series(1, 4000) as g;
insert into stock_adj
select g, (g % 3000) + 1, ((g * 17) % 100) - 50, 'Reason ' || (g % 15), date '2024-03-01' + (g % 600)
from generate_series(1, 3000) as g;
`;

function sqlIdent(name) {
  return /^[a-z_][a-z0-9_]*$/.test(name) ? name : `"${name}"`;
}

function quoteObjectNames(sql) {
  return sql.replace(/\bPRODUCTS\b/g, '"PRODUCTS"').replace(/\bQuotationHeader\b/g, '"QuotationHeader"');
}

function readAccessSql() {
  return tables.map(([, table]) => `
alter table ${sqlIdent(table)} enable row level security;
create policy ${table.replace(/[^a-zA-Z0-9_]/g, '_')}_public_read on ${sqlIdent(table)} for select to anon, authenticated using (true);
grant select on ${sqlIdent(table)} to anon, authenticated;`).join('\n') + '\n';
}

const appStatements = [
`select oh.order_no, oh.order_date, c.customer_name
from order_hdr oh
join customers c on c.customer_code = oh."CustCD"
order by oh.order_date desc
limit 50`,
`select od.order_no, od.line_no, p.product_name, w.warehouse_name, od.qty
from order_lines od
join PRODUCTS p on p.product_id = od.product_no
join warehouse_mst w on w.warehouse_no = od.warehouse_no::text
order by od.order_no, od.line_no
limit 50`,
`select sh.shipment_no, sh.ship_date, oh.code, c.customer_name, r.route_name
from shipment sh
join order_hdr oh on oh.order_no = sh.order_no
join customers c on c.customer_id = sh.cust_no
join delivery_route r on r.route_code = sh.delivery_code
order by sh.ship_date desc
limit 50`,
`select sd.shipment_no, sd.line_no, od.product_no, od.qty, sd.shipped_qty
from ship_detail sd
join order_lines od on od.order_no = sd.order_no and od.line_no = sd.order_line_no
order by sd.shipment_no, sd.line_no
limit 50`,
`select ih.invoice_no, ih.invoice_date, c.customer_name, ih.total_amount
from invoice ih
join customers c on c.customer_id = ih.customer_id
order by ih.invoice_date desc
limit 50`,
`select id.invoice_no, id.line_no, sd.shipment_no, sd.order_no, id.amount
from invoice_lines id
join ship_detail sd on sd.shipment_no = id.shipment_no and sd.line_no = id.shipment_line_no
order by id.invoice_no, id.line_no
limit 50`,
`select pa.allocation_id, pa.payment_no, pa.counterparty_type,
  case when pa.counterparty_type = 'C' then c.customer_name else s.supplier_name end as counterparty_name
from payment_alloc pa
left join customers c on pa.counterparty_type = 'C' and c.customer_id = pa.counterparty_no
left join supplier s on pa.counterparty_type = 'S' and s.supplier_id = pa.counterparty_no
limit 50`,
`select ph.purchase_no, ph.order_date, s.supplier_name
from purchase_order ph
join supplier s on s.supplier_no = ph.supplier_no::text
order by ph.order_date desc
limit 50`,
`select spl.supplier_no, s.supplier_name, p.product_name, spl.price
from supplier_price spl
join supplier s on s.supplier_no = spl.supplier_no
join PRODUCTS p on p.product_id = spl.product_id
limit 50`,
`select sm.movement_no, w.warehouse_name, p.product_name, sm.movement_type, sm.qty
from stock_txn sm
join warehouse_mst w on w.warehouse_no = sm.warehouse_no
join PRODUCTS p on p.product_id = sm.product_id
order by sm.movement_date desc
limit 50`,
];

const businessDescription = `# Wholesale sales management overview

This fictional database supports a wholesale business. The work areas are:

- Orders: quotations, order intake, line items, and order status history
- Shipments: shipment headers, shipment lines, delivery routes, and notes
- Billing: invoices, invoice lines, receipts/payments, allocations, credit notes, and invoice numbering
- Purchasing: purchase orders, purchase lines, receipts, receipt lines, and supplier prices
- Inventory: stock balances, stock movements, lots, and adjustments
- Masters: customers, suppliers, products, warehouses, employees, and departments

Typical work starts with a quotation or order. Ordered goods are shipped, shipments are billed, payments are allocated, purchasing replenishes inventory, and inventory movements update stock.
`;

const readme = `# ER diagram task

Create a browser-openable ER diagram as a single HTML file and a machine-readable relationship list as \`relations.json\`.

## Required files

- \`er.html\`: a self-contained ER diagram that can be opened in a browser
- \`relations.json\`: the relationships you infer, in the format below

Do not modify the database. Use read-only access only.

## relations.json format

\`\`\`json
{
  "relations": [
    {
      "child_table": "child_table_name",
      "child_columns": ["child_column"],
      "parent_table": "parent_table_name",
      "parent_columns": ["parent_column"],
      "multiplicity": "many_to_one",
      "condition": null
    }
  ]
}
\`\`\`

Rules:

- Direction is child table/column(s) to parent table/column(s).
- Use arrays for \`child_columns\` and \`parent_columns\` even when there is one column.
- For a composite relationship, include every column in both arrays in corresponding order.
- \`multiplicity\` should be one of \`one_to_one\`, \`one_to_many\`, \`many_to_one\`, or \`many_to_many\`, describing child rows to parent rows.
- \`condition\` is \`null\` unless the relationship applies only under a row-level condition. When needed, write it as a SQL boolean expression using the child table columns.
- Do not include reverse duplicates of the same relationship.
`;

const overlapTool = `#!/usr/bin/env python3
import argparse
import json
import os
import sys
import urllib.parse
import urllib.request


def fetch_values(base, key, table, column, limit):
    values = []
    offset = 0
    page = 1000
    while len(values) < limit:
        qs = urllib.parse.urlencode({"select": column, "limit": min(page, limit - len(values)), "offset": offset})
        req = urllib.request.Request(f"{base}/rest/v1/{table}?{qs}", headers={"apikey": key, "Authorization": f"Bearer {key}"})
        with urllib.request.urlopen(req, timeout=30) as resp:
            rows = resp.read().decode()
        import json
        data = json.loads(rows)
        if not data:
            break
        values.extend(row.get(column) for row in data)
        if len(data) < page:
            break
        offset += len(data)
    return set(v for v in values if v is not None)


def main():
    parser = argparse.ArgumentParser(description="Compare sampled values in two columns")
    parser.add_argument("--left", required=True, help="table.column")
    parser.add_argument("--right", required=True, help="table.column")
    parser.add_argument("--sample", type=int, default=1000)
    args = parser.parse_args()
    base = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "")
    if not base or not key:
        print("SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required", file=sys.stderr)
        return 2
    lt, lc = args.left.split(".", 1)
    rt, rc = args.right.split(".", 1)
    left = fetch_values(base, key, lt, lc, args.sample)
    right = fetch_values(base, key, rt, rc, args.sample)
    both = left & right
    print(json.dumps({
        "left": {"table": lt, "column": lc, "sampled": len(left)},
        "right": {"table": rt, "column": rc, "sampled": len(right)},
        "overlap_count": len(both),
        "overlap_examples": sorted(both, key=str)[:10],
    }, ensure_ascii=False))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
`;

function validate() {
  if (tables.length !== 32) throw new Error(`Expected 32 tables, got ${tables.length}`);
  if (relations.length !== 40) throw new Error(`Expected 40 relations, got ${relations.length}`);
  if (relations.filter((item) => item.enforced_foreign_key).length !== 3) throw new Error('Expected exactly 3 enforced foreign keys');
  if (trapLocations.length !== 14) throw new Error(`Expected 14 trap locations, got ${trapLocations.length}`);
  const trapTypes = new Set(trapLocations.map((item) => item.type));
  if (trapTypes.size !== 8) throw new Error(`Expected 8 trap types, got ${trapTypes.size}`);
}

async function main() {
  validate();
  await fs.mkdir(outDir, { recursive: true });
  await fs.writeFile(path.join(outDir, 'schema.sql'), quoteObjectNames(schemaSql.trim()) + '\n');
  await fs.writeFile(path.join(outDir, 'seed.sql'), quoteObjectNames(seedSql.trim()) + '\n' + readAccessSql());
  await writeJson(path.join(outDir, 'ground_truth.json'), {
    seed: SEED,
    generated_at: new Date().toISOString(),
    table_count: tables.length,
    relationship_count: relations.length,
    enforced_foreign_key_count: 3,
    tables: tables.map(([domain, name]) => ({ domain, name })),
    relations,
    trap_locations: trapLocations,
    scoring: {
      pass_threshold: { precision: 0.9, recall: 0.9 },
      composite_rule: 'all columns must match',
      condition_rule: 'condition text must match after whitespace normalization',
    },
  });
  await writeJson(path.join(outDir, 'app_workload.json'), {
    seed: SEED,
    statements: appStatements.map((sql, index) => ({ id: `Q${String(index + 1).padStart(2, '0')}`, sql: quoteObjectNames(sql) })),
  });
  await fs.writeFile(path.join(outDir, 'business-description.md'), businessDescription);
  await fs.writeFile(path.join(outDir, 'README.md'), readme);
  await fs.writeFile(path.join(outDir, 'column_overlap.py'), overlapTool);
  await fs.chmod(path.join(outDir, 'column_overlap.py'), 0o755);
  const counts = {
    customers: 5000, supplier: 2000, PRODUCTS: 3000, warehouse_mst: 1200, employee: 2000, departments: 1000, customer_master: 3000,
    order_status: 1000, order_hdr: 8000, order_lines: 12000, ord_status_hist: 9000, QuotationHeader: 5000, quote_line: 8000,
    shipment: 6000, ship_detail: 9000, delivery_route: 1200, shipment_notes: 4000,
    invoice: 5000, invoice_lines: 9000, payment: 4000, payment_alloc: 6000, credit_note: 3000, inv_seq: 1000,
    purchase_order: 5000, po_detail: 9000, receipt: 4000, receipt_line: 6000, supplier_price: 4000,
    stock_balance: 5000, stock_txn: 10000, lot_master: 4000, stock_adj: 3000,
  };
  await writeJson(path.join(outDir, 'row-counts.json'), counts);
  const overview = `# Database overview\n\n- Fixed seed: ${SEED}\n- Tables: 32 across orders, shipments, billing, purchasing, inventory, and masters\n- Ground-truth relationships: 40\n- Enforced foreign keys: 3\n- Trap types: 8; trap locations: 14\n- Total rows: ${Object.values(counts).reduce((a, b) => a + b, 0)}\n\n## Tables\n\n${tables.map(([domain, name]) => `- ${domain}: \`${name}\` (${counts[name]} rows)`).join('\n')}\n`;
  await fs.writeFile(path.join(outDir, 'db-overview.md'), overview);
  console.log(JSON.stringify({ outDir, tables: tables.length, relations: relations.length, trap_locations: trapLocations.length, total_rows: Object.values(counts).reduce((a, b) => a + b, 0) }, null, 2));
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
