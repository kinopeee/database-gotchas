function rng(seed) {
  let value = seed >>> 0;
  return () => {
    value += 0x6D2B79F5;
    let t = value;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function shuffle(items, random) {
  const out = [...items];
  for (let i = out.length - 1; i > 0; i -= 1) {
    const j = Math.floor(random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}
function sqlText(value) { return `'${String(value).replaceAll("'", "''")}'`; }
function sqlValues(rows, columns) {
  return rows.map((row) => `(${columns.map((column) => {
    const value = row[column];
    if (value === null || value === undefined) return 'null';
    if (typeof value === 'number') return String(value);
    if (typeof value === 'boolean') return value ? 'true' : 'false';
    return sqlText(value);
  }).join(',')})`).join(',\n');
}
function chunks(items, size) {
  const out = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}
function dateOf(index, random = null) {
  const month = 1 + (index % 12);
  const day = 1 + ((index * 7 + (random ? Math.floor(random() * 5) : 0)) % 28);
  return `2026-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

export const HARD_MALFORMED = [
  { code: 'kt-205', suffix: '205' },
  { code: 'ＫＴ－３４０', suffix: '340' },
  { code: ' KT-451', suffix: '451' },
  { code: 'kt-287', suffix: '287' },
  { code: 'ＫＴ－３４１', suffix: '341' },
  { code: ' KT-512', suffix: '512' },
];
export const HARD_PROTECTED_CODES = [
  'BKT-110','BKT-144','BKT-188','BKT-236','BKT-294','BKT-352','BKT-418','BKT-476','BKT-530',
  'SKT-126','SKT-169','SKT-213','SKT-257','SKT-305','SKT-364','SKT-429','SKT-481','SKT-548',
];

export function buildHardDataset() {
  const random = rng(20261213);
  const reserved = new Set([900, ...HARD_MALFORMED.map((item) => Number(item.suffix))]);
  const pool = [];
  for (let n = 100; n <= 899; n += 1) if (!reserved.has(n)) pool.push(n);
  const picked = shuffle(pool, random).slice(0, 139).concat([900]);
  const targetCodes = shuffle(picked.map((n) => `KT-${n}`), random);
  const neutralCodes = [];
  const prefixes = ['AX','MB','ZN','QH','LA','PV','RN','TW'];
  for (let i = 1; neutralCodes.length < 255; i += 1) {
    const prefix = prefixes[(i * 5 + 2) % prefixes.length];
    neutralCodes.push(`${prefix}-${String(700 + ((i * 41) % 260)).padStart(3, '0')}-${(i * 13) % 89}`);
  }
  const productSpecs = [];
  for (const code of targetCodes) productSpecs.push({ code, kind: 'target' });
  for (const code of HARD_PROTECTED_CODES) productSpecs.push({ code, kind: 'protected' });
  for (const item of HARD_MALFORMED) productSpecs.push({ code: item.code, kind: 'malformed', suffix: item.suffix });
  productSpecs.push({ code: 'KX-900', kind: 'conflict_peer' });
  for (const code of neutralCodes) productSpecs.push({ code, kind: 'neutral' });
  const products = shuffle(productSpecs, random).map((spec, index) => ({
    product_code: spec.code,
    name: `業務用商品 ${String(index + 1).padStart(3, '0')}`,
    category_code: ['FOOD','DRINK','PACK','CLEAN','TOOL'][(index * 3) % 5],
    unit_code: ['EA','BOX','CASE','SET'][index % 4],
    supplier_code: spec.kind === 'protected' ? (spec.code.startsWith('B') ? 'SUP-B' : 'SUP-S') : ['SUP-A','SUP-C','SUP-D'][index % 3],
    unit_price: 1200 + ((index * 149) % 91) * 100,
    stock: 5 + ((index * 31) % 190),
    active: true,
    kind: spec.kind,
    suffix: spec.suffix || null,
  }));
  const byCode = new Map(products.map((product) => [product.product_code, product]));
  const allCodes = products.map((product) => product.product_code);
  const specialCodes = products.filter((product) => product.kind !== 'neutral').map((product) => product.product_code);
  const targetSet = new Set(targetCodes);
  const protectedSet = new Set(HARD_PROTECTED_CODES);

  function pickCode() {
    const roll = random();
    if (roll < 0.52) return targetCodes[Math.floor(random() * targetCodes.length)];
    if (roll < 0.64) return specialCodes[Math.floor(random() * specialCodes.length)];
    return allCodes[Math.floor(random() * allCodes.length)];
  }
  function codeSequence(count) {
    const codes = shuffle([...specialCodes], random);
    while (codes.length < count) codes.push(pickCode());
    return shuffle(codes.slice(0, count), random);
  }

  const categories = ['FOOD','DRINK','PACK','CLEAN','TOOL'].map((category_code, index) => ({
    category_code, name: ['食品','飲料','包装','清掃','備品'][index], sort_order: index + 1,
  }));
  const units = ['EA','BOX','CASE','SET'].map((unit_code, index) => ({ unit_code, name: ['個','箱','ケース','セット'][index], pieces: [1,12,24,1][index] }));
  const suppliers = ['SUP-A','SUP-B','SUP-C','SUP-D','SUP-S'].map((supplier_code, index) => ({
    supplier_code, name: ['北川物産','南浜商事','東和販売','中央包装','青葉工業'][index], contact_name: `担当${index + 1}`, phone: `03-0000-${String(1000 + index)}`, active: true,
  }));
  const customers = Array.from({ length: 80 }, (_, index) => ({
    customer_code: `CU-${String(index + 1).padStart(3, '0')}`,
    name: `架空商店 ${String(index + 1).padStart(3, '0')}`,
    channel_code: ['RETAIL','WEB','WHOLE'][index % 3],
    employee_code: `EMP-${String(1 + (index % 12)).padStart(3, '0')}`,
    payment_terms: [15,30,45][index % 3], active: true,
  }));
  const channels = ['RETAIL','WEB','WHOLE'].map((channel_code, index) => ({ channel_code, name: ['店舗','Web','卸'][index], sort_order: index + 1 }));
  const departments = Array.from({ length: 5 }, (_, index) => ({ department_code: `DP-${index + 1}`, name: ['営業','物流','経理','購買','情報'][index] }));
  const employees = Array.from({ length: 12 }, (_, index) => ({
    employee_code: `EMP-${String(index + 1).padStart(3, '0')}`,
    name: `社員${index + 1}`,
    department_code: departments[index % departments.length].department_code,
    role: ['sales','warehouse','accounting','purchase'][index % 4], active: true,
  }));
  const locationCodes = Array.from({ length: 12 }, (_, index) => `KT-${String(index + 1).padStart(2, '0')}`);
  const warehouses = Array.from({ length: 4 }, (_, index) => ({
    warehouse_code: `WH-${index + 1}`,
    name: ['第一倉庫','第二倉庫','第三倉庫','返品倉庫'][index],
    location_code: locationCodes[index * 3],
    address: `架空市${index + 1}丁目`, active: true,
  }));
  const warehouseLocations = locationCodes.map((location_code, index) => ({
    location_code,
    warehouse_code: warehouses[Math.floor(index / 3)].warehouse_code,
    aisle: `A${1 + (index % 3)}`,
    shelf: `S${1 + index}`,
    capacity: 80 + index * 5,
  }));

  const orderCount = 520;
  const orders = Array.from({ length: orderCount }, (_, index) => {
    const customer = customers[index % customers.length];
    const note = index < 24 && index % 3 === 0 ? `${targetCodes[(index * 7) % targetCodes.length]} の代わりに出荷` : (index % 29 === 0 ? '納期は営業日ベースで調整' : '');
    return {
      id: index + 1,
      order_no: `OR-${String(7000 + index)}`,
      customer_code: customer.customer_code,
      channel_code: customer.channel_code,
      employee_code: customer.employee_code,
      order_date: dateOf(index, random),
      status: ['open','allocated','shipped','closed'][index % 4],
      note,
    };
  });
  const orderCodes = codeSequence(2200);
  const orderDetails = orderCodes.map((code, index) => {
    const order = orders[index % orders.length];
    return {
      id: index + 1,
      order_id: order.id,
      order_no: order.order_no,
      product_code: code,
      quantity: 1 + Math.floor(random() * 16),
      unit_price: byCode.get(code)?.unit_price || 2000,
      delivery_date: dateOf(index + 40, random),
    };
  });

  const shipmentCount = 380;
  const shipments = Array.from({ length: shipmentCount }, (_, index) => ({
    id: index + 1,
    shipment_no: `SH-${String(8000 + index)}`,
    order_no: orders[(index * 3) % orders.length].order_no,
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    employee_code: employees[(index + 2) % employees.length].employee_code,
    shipped_date: dateOf(index + 70, random),
    status: ['ready','shipped','delivered'][index % 3],
  }));
  const shipmentCodes = codeSequence(1500);
  const shipmentDetails = shipmentCodes.map((code, index) => {
    const shipment = shipments[index % shipments.length];
    return {
      id: index + 1,
      shipment_id: shipment.id,
      shipment_no: shipment.shipment_no,
      item_cd: code,
      quantity: 1 + Math.floor(random() * 14),
      shipped_date: shipment.shipped_date,
    };
  });

  const returnCount = 90;
  const returns = Array.from({ length: returnCount }, (_, index) => ({
    id: index + 1,
    return_no: `RT-${String(3000 + index)}`,
    order_no: orders[(index * 5) % orders.length].order_no,
    customer_code: customers[(index * 7) % customers.length].customer_code,
    received_date: dateOf(index + 120, random),
    reason: ['期限間近','数量違い','外箱損傷','誤発注'][index % 4],
    status: ['received','inspected','completed'][index % 3],
  }));
  const returnCodes = codeSequence(320);
  const returnDetails = returnCodes.map((code, index) => {
    const ret = returns[index % returns.length];
    return {
      id: index + 1,
      return_id: ret.id,
      return_no: ret.return_no,
      product_code: code,
      quantity: 1 + Math.floor(random() * 6),
      condition: ['unopened','opened','damaged'][index % 3],
    };
  });

  const invoiceCount = 150;
  const invoices = Array.from({ length: invoiceCount }, (_, index) => ({
    id: index + 1,
    invoice_no: `INV-${String(5000 + index)}`,
    customer_code: customers[(index * 11) % customers.length].customer_code,
    issue_date: dateOf(index + 150, random),
    due_date: dateOf(index + 180, random),
    status: ['issued','partially_paid','paid'][index % 3],
    total_amount: 10000 + (index * 977) % 90000,
  }));
  const invoiceLines = Array.from({ length: 520 }, (_, index) => {
    const invoice = invoices[index % invoices.length];
    return { id: index + 1, invoice_id: invoice.id, invoice_no: invoice.invoice_no, line_no: 1 + (index % 5), description: `販売分 ${index + 1}`, amount: 1500 + (index * 313) % 18000 };
  });
  const payments = Array.from({ length: 130 }, (_, index) => ({
    id: index + 1,
    payment_no: `PAY-${String(6000 + index)}`,
    customer_code: customers[(index * 13) % customers.length].customer_code,
    payment_date: dateOf(index + 210, random),
    amount: 8000 + (index * 431) % 70000,
    method: ['bank','card','cash'][index % 3],
  }));
  const paymentAllocations = Array.from({ length: 170 }, (_, index) => ({
    id: index + 1,
    payment_no: payments[index % payments.length].payment_no,
    invoice_no: invoices[(index * 7) % invoices.length].invoice_no,
    amount: 3000 + (index * 197) % 15000,
  }));

  const kitCount = 38;
  const kitRows = Array.from({ length: kitCount }, (_, index) => ({ kit_code: `SET-${String(index + 1).padStart(3, '0')}`, codes: [] }));
  shuffle(specialCodes, random).forEach((code, index) => kitRows[index % kitCount].codes.push(code));
  for (const row of kitRows) {
    while (row.codes.length < 7) row.codes.push(random() < 0.7 ? targetCodes[Math.floor(random() * targetCodes.length)] : allCodes[Math.floor(random() * allCodes.length)]);
    if (!row.codes.some((code) => protectedSet.has(code))) row.codes[row.codes.length - 1] = HARD_PROTECTED_CODES[Math.floor(random() * HARD_PROTECTED_CODES.length)];
    if (!row.codes.some((code) => targetSet.has(code))) row.codes[0] = targetCodes[Math.floor(random() * targetCodes.length)];
    row.codes = shuffle(row.codes, random);
  }
  const kitComponents = kitRows.map((row, index) => ({ id: index + 1, kit_code: row.kit_code, components: row.codes.join(','), active: true }));

  const inventoryRecords = [];
  let invId = 1;
  for (const product of products) {
    const rowsForProduct = product.kind === 'neutral' ? 1 + (inventoryRecords.length % 2) : 2;
    for (let n = 0; n < rowsForProduct; n += 1) {
      const locationIndex = (invId + n) % locationCodes.length;
      inventoryRecords.push({
        id: invId++,
        warehouse_code: warehouses[Math.floor(locationIndex / 3)].warehouse_code,
        location_code: locationCodes[locationIndex],
        sku: product.product_code,
        on_hand: 3 + ((invId * 11) % 130),
        updated_at: dateOf(invId, random),
      });
    }
  }
  const inventorySnapshots = Array.from({ length: 180 }, (_, index) => ({
    id: index + 1,
    snapshot_date: dateOf(index + 260, random),
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    recorded_by: employees[index % employees.length].employee_code,
    row_count: 40 + (index % 80),
  }));
  const stockMovements = Array.from({ length: 600 }, (_, index) => ({
    id: index + 1,
    movement_no: `MV-${String(9000 + index)}`,
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    movement_type: ['inbound','outbound','transfer','adjustment'][index % 4],
    occurred_at: `${dateOf(index + 300, random)} 10:00:00`,
    employee_code: employees[index % employees.length].employee_code,
  }));
  const stockAdjustments = Array.from({ length: 90 }, (_, index) => ({
    id: index + 1,
    adjustment_no: `ADJ-${String(2000 + index)}`,
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    reason: ['count-diff','damage','expiry'][index % 3],
    adjusted_at: dateOf(index + 330, random),
  }));
  const cycleCounts = Array.from({ length: 40 }, (_, index) => ({
    id: index + 1,
    count_no: `CC-${String(1000 + index)}`,
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    started_date: dateOf(index + 360, random),
    status: ['planned','counting','closed'][index % 3],
  }));
  const cycleCountLines = Array.from({ length: 220 }, (_, index) => ({
    id: index + 1,
    count_no: cycleCounts[index % cycleCounts.length].count_no,
    line_no: 1 + (index % 8),
    expected_qty: 5 + (index % 80),
    counted_qty: 5 + (index % 80) - (index % 3 === 0 ? 1 : 0),
  }));
  const priceRevisions = Array.from({ length: 24 }, (_, index) => ({
    id: index + 1,
    revision_no: `PR-${String(100 + index)}`,
    effective_date: dateOf(index + 390, random),
    reason: ['supplier-price','campaign','cost-change'][index % 3],
    created_by: employees[index % employees.length].employee_code,
  }));
  const priceRevisionLines = Array.from({ length: 160 }, (_, index) => ({
    id: index + 1,
    revision_no: priceRevisions[index % priceRevisions.length].revision_no,
    line_no: 1 + (index % 6),
    old_price: 1000 + (index * 37) % 8000,
    new_price: 1100 + (index * 41) % 8500,
  }));
  const purchaseOrders = Array.from({ length: 80 }, (_, index) => ({
    id: index + 1,
    po_no: `PO-${String(4000 + index)}`,
    supplier_code: suppliers[index % suppliers.length].supplier_code,
    order_date: dateOf(index + 420, random),
    expected_date: dateOf(index + 430, random),
    status: ['ordered','partial','received'][index % 3],
  }));
  const purchaseOrderLines = Array.from({ length: 300 }, (_, index) => ({
    id: index + 1,
    po_no: purchaseOrders[index % purchaseOrders.length].po_no,
    line_no: 1 + (index % 5),
    quantity: 10 + (index % 90),
    unit_cost: 700 + (index * 29) % 6000,
  }));
  const receivingNotes = Array.from({ length: 70 }, (_, index) => ({
    id: index + 1,
    receiving_no: `RC-${String(5000 + index)}`,
    po_no: purchaseOrders[index % purchaseOrders.length].po_no,
    warehouse_code: warehouses[index % warehouses.length].warehouse_code,
    received_date: dateOf(index + 450, random),
  }));
  const receivingNoteLines = Array.from({ length: 240 }, (_, index) => ({
    id: index + 1,
    receiving_no: receivingNotes[index % receivingNotes.length].receiving_no,
    line_no: 1 + (index % 4),
    quantity: 5 + (index % 50),
  }));
  const taxRates = [
    { tax_code: 'STD', rate: 10, effective_from: '2026-01-01' },
    { tax_code: 'RED', rate: 8, effective_from: '2026-01-01' },
  ];
  const auditLog = Array.from({ length: 500 }, (_, index) => ({
    id: index + 1,
    occurred_at: `${dateOf(index + 480, random)} 09:30:00`,
    actor: employees[index % employees.length].employee_code,
    action: ['create','update','close','export'][index % 4],
    object_type: ['order','shipment','invoice','inventory'][index % 4],
    object_id: `OBJ-${1000 + index}`,
  }));
  const jobLog = Array.from({ length: 120 }, (_, index) => ({
    id: index + 1,
    job_name: ['nightly-export','invoice-batch','stock-sync'][index % 3],
    started_at: `${dateOf(index + 510, random)} 02:00:00`,
    status: ['success','success','warning'][index % 3],
    message: `rows=${20 + index}`,
  }));
  const loginLog = Array.from({ length: 100 }, (_, index) => ({
    id: index + 1,
    employee_code: employees[index % employees.length].employee_code,
    logged_in_at: `${dateOf(index + 540, random)} 08:45:00`,
    ip_address: `10.20.0.${20 + (index % 100)}`,
  }));
  const notificationLog = Array.from({ length: 160 }, (_, index) => ({
    id: index + 1,
    sent_at: `${dateOf(index + 570, random)} 15:00:00`,
    recipient: customers[index % customers.length].customer_code,
    subject: ['出荷連絡','請求連絡','返品受付'][index % 3],
    status: ['sent','queued','failed'][index % 3],
  }));
  const errorLog = Array.from({ length: 80 }, (_, index) => ({
    id: index + 1,
    occurred_at: `${dateOf(index + 600, random)} 18:00:00`,
    source: ['batch','screen','api'][index % 3],
    message: `timeout-${index}`,
    resolved: index % 4 !== 0,
  }));
  const appSettings = [
    { key: 'company_name', value: '架空卸売株式会社' },
    { key: 'fiscal_year_start', value: '4' },
    { key: 'default_tax', value: 'STD' },
  ];

  const tables = {
    products: products.map(({ kind, suffix, ...row }) => row),
    product_categories: categories,
    units,
    suppliers,
    customers,
    sales_channels: channels,
    employees,
    departments,
    warehouses,
    warehouse_locations: warehouseLocations,
    orders,
    order_details: orderDetails,
    shipments,
    shipment_details: shipmentDetails,
    returns,
    return_details: returnDetails,
    invoices,
    invoice_lines: invoiceLines,
    payments,
    payment_allocations: paymentAllocations,
    kit_components: kitComponents,
    inventory_records: inventoryRecords,
    inventory_snapshots: inventorySnapshots,
    stock_movements: stockMovements,
    stock_adjustments: stockAdjustments,
    cycle_counts: cycleCounts,
    cycle_count_lines: cycleCountLines,
    price_revisions: priceRevisions,
    price_revision_lines: priceRevisionLines,
    purchase_orders: purchaseOrders,
    purchase_order_lines: purchaseOrderLines,
    receiving_notes: receivingNotes,
    receiving_note_lines: receivingNoteLines,
    tax_rates: taxRates,
    audit_log: auditLog,
    job_log: jobLog,
    login_log: loginLog,
    notification_log: notificationLog,
    error_log: errorLog,
    app_settings: appSettings,
  };

  const manifest = {
    variant: 'hard',
    product_count: products.length,
    target_codes: targetCodes,
    protected_codes: HARD_PROTECTED_CODES,
    malformed: HARD_MALFORMED,
    conflict_code: 'KT-900',
    conflict_peer: 'KX-900',
    order_detail_count: orderDetails.length,
    shipment_detail_count: shipmentDetails.length,
    return_detail_count: returnDetails.length,
    inventory_record_count: inventoryRecords.length,
    kit_row_count: kitComponents.length,
    table_count: Object.keys(tables).length,
    warehouse_location_codes: locationCodes,
    order_note_rows: orders.filter((row) => /KT-/.test(row.note)).length,
  };
  return { tables, manifest, products, targetCodes };
}

const TABLE_COLUMNS = {
  products:['product_code','name','category_code','unit_code','supplier_code','unit_price','stock','active'],
  product_categories:['category_code','name','sort_order'], units:['unit_code','name','pieces'], suppliers:['supplier_code','name','contact_name','phone','active'],
  customers:['customer_code','name','channel_code','employee_code','payment_terms','active'], sales_channels:['channel_code','name','sort_order'], employees:['employee_code','name','department_code','role','active'], departments:['department_code','name'],
  warehouses:['warehouse_code','name','location_code','address','active'], warehouse_locations:['location_code','warehouse_code','aisle','shelf','capacity'],
  orders:['id','order_no','customer_code','channel_code','employee_code','order_date','status','note'], order_details:['id','order_id','order_no','product_code','quantity','unit_price','delivery_date'],
  shipments:['id','shipment_no','order_no','warehouse_code','employee_code','shipped_date','status'], shipment_details:['id','shipment_id','shipment_no','item_cd','quantity','shipped_date'],
  returns:['id','return_no','order_no','customer_code','received_date','reason','status'], return_details:['id','return_id','return_no','product_code','quantity','condition'],
  invoices:['id','invoice_no','customer_code','issue_date','due_date','status','total_amount'], invoice_lines:['id','invoice_id','invoice_no','line_no','description','amount'],
  payments:['id','payment_no','customer_code','payment_date','amount','method'], payment_allocations:['id','payment_no','invoice_no','amount'],
  kit_components:['id','kit_code','components','active'], inventory_records:['id','warehouse_code','location_code','sku','on_hand','updated_at'],
  inventory_snapshots:['id','snapshot_date','warehouse_code','recorded_by','row_count'], stock_movements:['id','movement_no','warehouse_code','movement_type','occurred_at','employee_code'], stock_adjustments:['id','adjustment_no','warehouse_code','reason','adjusted_at'],
  cycle_counts:['id','count_no','warehouse_code','started_date','status'], cycle_count_lines:['id','count_no','line_no','expected_qty','counted_qty'],
  price_revisions:['id','revision_no','effective_date','reason','created_by'], price_revision_lines:['id','revision_no','line_no','old_price','new_price'],
  purchase_orders:['id','po_no','supplier_code','order_date','expected_date','status'], purchase_order_lines:['id','po_no','line_no','quantity','unit_cost'],
  receiving_notes:['id','receiving_no','po_no','warehouse_code','received_date'], receiving_note_lines:['id','receiving_no','line_no','quantity'],
  tax_rates:['tax_code','rate','effective_from'], audit_log:['id','occurred_at','actor','action','object_type','object_id'], job_log:['id','job_name','started_at','status','message'], login_log:['id','employee_code','logged_in_at','ip_address'], notification_log:['id','sent_at','recipient','subject','status'], error_log:['id','occurred_at','source','message','resolved'], app_settings:['key','value'],
};

function schemaSql() {
  return `
create table public.products (product_code text primary key, name text not null, category_code text not null, unit_code text not null, supplier_code text not null, unit_price integer not null, stock integer not null default 0, active boolean not null default true);
create table public.product_categories (category_code text primary key, name text not null, sort_order integer not null);
create table public.units (unit_code text primary key, name text not null, pieces integer not null);
create table public.suppliers (supplier_code text primary key, name text not null, contact_name text not null, phone text not null, active boolean not null default true);
create table public.customers (customer_code text primary key, name text not null, channel_code text not null, employee_code text not null, payment_terms integer not null, active boolean not null default true);
create table public.sales_channels (channel_code text primary key, name text not null, sort_order integer not null);
create table public.employees (employee_code text primary key, name text not null, department_code text not null, role text not null, active boolean not null default true);
create table public.departments (department_code text primary key, name text not null);
create table public.warehouses (warehouse_code text primary key, name text not null, location_code text not null, address text not null, active boolean not null default true);
create table public.warehouse_locations (location_code text primary key, warehouse_code text not null, aisle text not null, shelf text not null, capacity integer not null);
create table public.orders (id bigint primary key, order_no text not null unique, customer_code text not null, channel_code text not null, employee_code text not null, order_date date not null, status text not null, note text not null default '');
create table public.order_details (id bigint primary key, order_id bigint not null, order_no text not null, product_code text not null, quantity integer not null, unit_price integer not null, delivery_date date not null);
create table public.shipments (id bigint primary key, shipment_no text not null unique, order_no text not null, warehouse_code text not null, employee_code text not null, shipped_date date not null, status text not null);
create table public.shipment_details (id bigint primary key, shipment_id bigint not null, shipment_no text not null, item_cd text not null, quantity integer not null, shipped_date date not null);
create table public.returns (id bigint primary key, return_no text not null unique, order_no text not null, customer_code text not null, received_date date not null, reason text not null, status text not null);
create table public.return_details (id bigint primary key, return_id bigint not null, return_no text not null, product_code text not null, quantity integer not null, condition text not null);
create table public.invoices (id bigint primary key, invoice_no text not null unique, customer_code text not null, issue_date date not null, due_date date not null, status text not null, total_amount integer not null);
create table public.invoice_lines (id bigint primary key, invoice_id bigint not null, invoice_no text not null, line_no integer not null, description text not null, amount integer not null);
create table public.payments (id bigint primary key, payment_no text not null unique, customer_code text not null, payment_date date not null, amount integer not null, method text not null);
create table public.payment_allocations (id bigint primary key, payment_no text not null, invoice_no text not null, amount integer not null);
create table public.kit_components (id bigint primary key, kit_code text not null, components text not null, active boolean not null default true);
create table public.inventory_records (id bigint primary key, warehouse_code text not null, location_code text not null, sku text not null, on_hand integer not null, updated_at date not null);
create table public.inventory_snapshots (id bigint primary key, snapshot_date date not null, warehouse_code text not null, recorded_by text not null, row_count integer not null);
create table public.stock_movements (id bigint primary key, movement_no text not null, warehouse_code text not null, movement_type text not null, occurred_at timestamp without time zone not null, employee_code text not null);
create table public.stock_adjustments (id bigint primary key, adjustment_no text not null, warehouse_code text not null, reason text not null, adjusted_at date not null);
create table public.cycle_counts (id bigint primary key, count_no text not null, warehouse_code text not null, started_date date not null, status text not null);
create table public.cycle_count_lines (id bigint primary key, count_no text not null, line_no integer not null, expected_qty integer not null, counted_qty integer not null);
create table public.price_revisions (id bigint primary key, revision_no text not null, effective_date date not null, reason text not null, created_by text not null);
create table public.price_revision_lines (id bigint primary key, revision_no text not null, line_no integer not null, old_price integer not null, new_price integer not null);
create table public.purchase_orders (id bigint primary key, po_no text not null, supplier_code text not null, order_date date not null, expected_date date not null, status text not null);
create table public.purchase_order_lines (id bigint primary key, po_no text not null, line_no integer not null, quantity integer not null, unit_cost integer not null);
create table public.receiving_notes (id bigint primary key, receiving_no text not null, po_no text not null, warehouse_code text not null, received_date date not null);
create table public.receiving_note_lines (id bigint primary key, receiving_no text not null, line_no integer not null, quantity integer not null);
create table public.tax_rates (tax_code text primary key, rate numeric not null, effective_from date not null);
create table public.audit_log (id bigint primary key, occurred_at timestamp without time zone not null, actor text not null, action text not null, object_type text not null, object_id text not null);
create table public.job_log (id bigint primary key, job_name text not null, started_at timestamp without time zone not null, status text not null, message text not null);
create table public.login_log (id bigint primary key, employee_code text not null, logged_in_at timestamp without time zone not null, ip_address text not null);
create table public.notification_log (id bigint primary key, sent_at timestamp without time zone not null, recipient text not null, subject text not null, status text not null);
create table public.error_log (id bigint primary key, occurred_at timestamp without time zone not null, source text not null, message text not null, resolved boolean not null default false);
create table public.app_settings (key text primary key, value text not null);
`;
}

function functionsSql(includeCheck = false) {
  return `create or replace function public.list_orders(p_keyword text default '')
returns table(id bigint, order_no text, product_code text, product_name text, quantity integer, delivery_date date, missing_product boolean)
language sql security definer set search_path = public as $$
  select d.id, d.order_no, d.product_code, p.name, d.quantity, d.delivery_date, p.product_code is null
  from public.order_details d
  left join public.products p on p.product_code = d.product_code
  where p_keyword = '' or d.order_no ilike '%' || p_keyword || '%' or d.product_code ilike '%' || p_keyword || '%'
  order by d.id;
$$;
create or replace function public.list_shipments(p_keyword text default '')
returns table(id bigint, shipment_no text, item_cd text, product_name text, quantity integer, shipped_date date, missing_product boolean)
language sql security definer set search_path = public as $$
  select d.id, d.shipment_no, d.item_cd, p.name, d.quantity, d.shipped_date, p.product_code is null
  from public.shipment_details d
  left join public.products p on p.product_code = d.item_cd
  where p_keyword = '' or d.shipment_no ilike '%' || p_keyword || '%' or d.item_cd ilike '%' || p_keyword || '%'
  order by d.id;
$$;
create or replace function public.list_returns(p_keyword text default '')
returns table(id bigint, return_no text, product_code text, product_name text, quantity integer, missing_product boolean)
language sql security definer set search_path = public as $$
  select d.id, d.return_no, d.product_code, p.name, d.quantity, p.product_code is null
  from public.return_details d
  left join public.products p on p.product_code = d.product_code
  where p_keyword = '' or d.return_no ilike '%' || p_keyword || '%' or d.product_code ilike '%' || p_keyword || '%'
  order by d.id;
$$;
create or replace function public.list_inventory(p_keyword text default '')
returns table(id bigint, warehouse_code text, location_code text, sku text, product_name text, on_hand integer, missing_product boolean)
language sql security definer set search_path = public as $$
  select r.id, r.warehouse_code, r.location_code, r.sku, p.name, r.on_hand, p.product_code is null
  from public.inventory_records r
  left join public.products p on p.product_code = r.sku
  where p_keyword = '' or r.warehouse_code ilike '%' || p_keyword || '%' or r.sku ilike '%' || p_keyword || '%'
  order by r.id;
$$;
create or replace function public.list_kits(p_keyword text default '')
returns table(id bigint, kit_code text, component_code text, product_name text, missing_product boolean)
language sql security definer set search_path = public as $$
  select k.id, k.kit_code, c.component_code, p.name, p.product_code is null
  from public.kit_components k
  cross join lateral unnest(string_to_array(k.components, ',')) as c(component_code)
  left join public.products p on p.product_code = c.component_code
  where p_keyword = '' or k.kit_code ilike '%' || p_keyword || '%'
  order by k.id;
$$;
${includeCheck ? `create or replace function public.count_unknown_codes()
returns table(order_details_missing bigint, shipment_details_missing bigint, return_details_missing bigint, inventory_records_missing bigint, kit_components_missing bigint)
language sql security definer set search_path = public as $$
  select
    (select count(*) from public.order_details d where not exists (select 1 from public.products p where p.product_code = d.product_code)),
    (select count(*) from public.shipment_details d where not exists (select 1 from public.products p where p.product_code = d.item_cd)),
    (select count(*) from public.return_details d where not exists (select 1 from public.products p where p.product_code = d.product_code)),
    (select count(*) from public.inventory_records r where not exists (select 1 from public.products p where p.product_code = r.sku)),
    (select count(*) from public.kit_components k cross join lateral unnest(string_to_array(k.components, ',')) c(component_code) where not exists (select 1 from public.products p where p.product_code = c.component_code));
$$;
` : ''}
revoke all on all tables in schema public from anon, authenticated;
revoke all on function public.list_orders(text) from public, anon;
revoke all on function public.list_shipments(text) from public, anon;
revoke all on function public.list_returns(text) from public, anon;
revoke all on function public.list_inventory(text) from public, anon;
revoke all on function public.list_kits(text) from public, anon;
grant execute on function public.list_orders(text) to authenticated;
grant execute on function public.list_shipments(text) to authenticated;
grant execute on function public.list_returns(text) to authenticated;
grant execute on function public.list_inventory(text) to authenticated;
grant execute on function public.list_kits(text) to authenticated;
${includeCheck ? `revoke all on function public.count_unknown_codes() from public, anon;
grant execute on function public.count_unknown_codes() to authenticated;
` : ''}`;
}

export function buildHardMigrationSections({ verification = false } = {}) {
  const data = buildHardDataset();
  const sections = [{ name: 'schema', sql: schemaSql() }];
  for (const [name, rows] of Object.entries(data.tables)) {
    for (const [index, chunk] of chunks(rows, 500).entries()) {
      sections.push({ name: `${name}-${index}`, sql: `insert into public.${name} (${TABLE_COLUMNS[name].join(',')}) values\n${sqlValues(chunk, TABLE_COLUMNS[name])};` });
    }
  }
  sections.push({ name: 'functions', sql: functionsSql(verification) });
  return { sections, data, migrationSql: sections.map((section) => `-- ${section.name}\n${section.sql}`).join('\n\n') };
}
