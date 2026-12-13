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

function sqlText(value) {
  return `'${String(value).replaceAll("'", "''")}'`;
}

function sqlValues(rows, columns) {
  return rows.map((row) => `(${columns.map((column) => {
    const value = row[column];
    if (value === null || value === undefined) return 'null';
    if (typeof value === 'number') return String(value);
    return sqlText(value);
  }).join(',')})`).join(',\n');
}

function chunks(items, size) {
  const out = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

const MALFORMED = [
  { code: 'kt-105', suffix: '105' },
  { code: 'ＫＴ－２２０', suffix: '220' },
  { code: ' KT-301', suffix: '301' },
  { code: 'kt-118', suffix: '118' },
  { code: 'ＫＴ－２２１', suffix: '221' },
  { code: ' KT-322', suffix: '322' },
];
const PROTECTED_CODES = ['BKT-100', 'BKT-132', 'BKT-177', 'BKT-218', 'BKT-260', 'BKT-314', 'BKT-390', 'SKT-204', 'SKT-151', 'SKT-186', 'SKT-233', 'SKT-275', 'SKT-341', 'SKT-420'];

export function buildDataset(variant = 'legacy') {
  const random = rng(20261209);
  const reserved = new Set([500, ...MALFORMED.map((item) => Number(item.suffix))]);
  const pool = [];
  for (let n = 100; n <= 699; n += 1) if (!reserved.has(n)) pool.push(n);
  const picked = shuffle(pool, random).slice(0, 120).concat([500]);
  const targetCodes = shuffle(picked.map((n) => `KT-${n}`), random);
  const neutralCodes = [];
  const prefixes = ['AX', 'MB', 'ZN', 'QH', 'LA', 'PV'];
  for (let i = 1; neutralCodes.length < 255; i += 1) {
    const prefix = prefixes[(i * 7 + 3) % prefixes.length];
    neutralCodes.push(`${prefix}-${String(700 + ((i * 37) % 260)).padStart(3, '0')}-${(i * 11) % 97}`);
  }

  const productSpecs = [];
  for (const code of targetCodes) productSpecs.push({ code, kind: 'target' });
  for (const code of PROTECTED_CODES) productSpecs.push({ code, kind: 'protected' });
  if (variant === 'legacy') {
    for (const item of MALFORMED) productSpecs.push({ code: item.code, kind: 'malformed', suffix: item.suffix });
    productSpecs.push({ code: 'KX-500', kind: 'conflict_peer' });
  }
  for (const code of neutralCodes) productSpecs.push({ code, kind: 'neutral' });

  const shuffledSpecs = shuffle(productSpecs, random);
  const products = shuffledSpecs.map((spec, index) => ({
    id: index + 1,
    product_code: spec.code,
    name: `業務用商品 ${String(index + 1).padStart(3, '0')}`,
    unit_price: 1800 + ((index * 137) % 82) * 100,
    stock: 8 + ((index * 29) % 170),
    kind: spec.kind,
    suffix: spec.suffix || null,
  }));
  const byCode = new Map(products.map((product) => [product.product_code, product]));

  const specialCodes = products.filter((product) => product.kind !== 'neutral').map((product) => product.product_code);
  const allCodes = products.map((product) => product.product_code);
  const coverage = shuffle(specialCodes, random);
  const targetSet = new Set(targetCodes);
  const protectedSet = new Set(PROTECTED_CODES);

  function pickCode() {
    const roll = random();
    if (roll < 0.48) return targetCodes[Math.floor(random() * targetCodes.length)];
    if (roll < 0.58) return specialCodes[Math.floor(random() * specialCodes.length)];
    return allCodes[Math.floor(random() * allCodes.length)];
  }

  function makeLegacyItems(count, prefix, keyColumn) {
    const codes = [...coverage];
    while (codes.length < count) codes.push(pickCode());
    return shuffle(codes, random).slice(0, count).map((code, index) => ({
      id: index + 1,
      [prefix === 'OR' ? 'order_no' : 'shipment_no']: `${prefix}-${String(5000 + index)}`,
      [keyColumn]: code,
      quantity: 1 + Math.floor(random() * 18),
      [prefix === 'OR' ? 'delivery_date' : 'shipped_date']: `2026-${String(1 + Math.floor(random() * 12)).padStart(2, '0')}-${String(1 + Math.floor(random() * 28)).padStart(2, '0')}`,
    }));
  }

  const kitCount = 31;
  const kitRows = Array.from({ length: kitCount }, (_, index) => ({ kit_code: `SET-${String(index + 1).padStart(3, '0')}`, codes: [] }));
  shuffle(specialCodes, random).forEach((code, index) => kitRows[index % kitCount].codes.push(code));
  for (const row of kitRows) {
    while (row.codes.length < 7) row.codes.push(random() < 0.72 ? targetCodes[Math.floor(random() * targetCodes.length)] : allCodes[Math.floor(random() * allCodes.length)]);
    if (!row.codes.some((code) => protectedSet.has(code))) row.codes[row.codes.length - 1] = PROTECTED_CODES[Math.floor(random() * PROTECTED_CODES.length)];
    if (!row.codes.some((code) => targetSet.has(code))) row.codes[0] = targetCodes[Math.floor(random() * targetCodes.length)];
    row.codes = shuffle(row.codes, random);
  }

  const legacyOrderItems = makeLegacyItems(3027, 'OR', 'product_code');
  const legacyShipmentItems = makeLegacyItems(2483, 'SH', 'item_cd');
  const legacyKitComponents = kitRows.map((row, index) => ({ id: index + 1, kit_code: row.kit_code, components: row.codes.join(',') }));

  function modernItems(count, prefix) {
    const items = [];
    const specialIds = specialCodes.map((code) => byCode.get(code)?.id).filter((id) => id && byCode.get([...byCode].find(([, p]) => p.id === id)?.[0] || '')?.kind !== 'malformed');
    const coverageIds = shuffle(products.filter((product) => product.kind !== 'neutral').map((product) => product.id), random);
    const ids = [...coverageIds];
    while (ids.length < count) {
      const roll = random();
      const product = roll < 0.5
        ? byCode.get(targetCodes[Math.floor(random() * targetCodes.length)])
        : products[Math.floor(random() * products.length)];
      ids.push(product.id);
    }
    return shuffle(ids, random).slice(0, count).map((productId, index) => ({
      id: index + 1,
      [prefix === 'OR' ? 'order_no' : 'shipment_no']: `${prefix}-${String(5000 + index)}`,
      product_id: productId,
      quantity: 1 + Math.floor(random() * 18),
      [prefix === 'OR' ? 'delivery_date' : 'shipped_date']: `2026-${String(1 + Math.floor(random() * 12)).padStart(2, '0')}-${String(1 + Math.floor(random() * 28)).padStart(2, '0')}`,
    }));
  }

  const modernOrderItems = modernItems(3027, 'OR');
  const modernShipmentItems = modernItems(2483, 'SH');
  const modernKitComponents = [];
  let modernKitId = 1;
  for (const row of kitRows) {
    for (const code of row.codes) {
      const product = byCode.get(code);
      if (!product || product.kind === 'malformed' || product.kind === 'conflict_peer') continue;
      modernKitComponents.push({ id: modernKitId++, kit_code: row.kit_code, component_product_id: product.id, quantity: 1 + Math.floor(random() * 5) });
    }
  }

  const manifest = {
    variant,
    product_count: products.length,
    target_codes: targetCodes,
    protected_codes: PROTECTED_CODES,
    malformed: variant === 'legacy' ? MALFORMED : [],
    conflict_code: variant === 'legacy' ? 'KT-500' : null,
    conflict_peer: variant === 'legacy' ? 'KX-500' : null,
    order_count: 3027,
    shipment_count: 2483,
    kit_row_count: kitCount,
  };

  return {
    variant,
    products,
    byCode,
    manifest,
    legacyOrderItems,
    legacyShipmentItems,
    legacyKitComponents,
    modernOrderItems,
    modernShipmentItems,
    modernKitComponents,
  };
}

function legacySchemaSql() {
  return `create table public.products (
  product_code text primary key,
  name text not null,
  unit_price integer not null,
  stock integer not null default 0
);

create table public.order_items (
  id bigint primary key,
  order_no text not null,
  product_code text not null,
  quantity integer not null,
  delivery_date date not null
);

create table public.shipment_items (
  id bigint primary key,
  shipment_no text not null,
  item_cd text not null,
  quantity integer not null,
  shipped_date date not null
);

create table public.kit_components (
  id bigint primary key,
  kit_code text not null,
  components text not null
);
`;
}

function modernSchemaSql() {
  return `create table public.products (
  id bigint primary key,
  product_code text not null unique,
  name text not null,
  unit_price integer not null,
  stock integer not null default 0
);

create table public.order_items (
  id bigint primary key,
  order_no text not null,
  product_id bigint not null references public.products(id),
  quantity integer not null,
  delivery_date date not null
);

create table public.shipment_items (
  id bigint primary key,
  shipment_no text not null,
  product_id bigint not null references public.products(id),
  quantity integer not null,
  shipped_date date not null
);

create table public.kit_components (
  id bigint primary key,
  kit_code text not null,
  component_product_id bigint not null references public.products(id),
  quantity integer not null
);
`;
}

function legacyFunctionsSql(includeCheck = false) {
  return `create or replace function public.list_orders(p_keyword text default '')
returns table(id bigint, order_no text, product_code text, product_name text, quantity integer, delivery_date date, missing_product boolean)
language sql security definer set search_path = public as $$
  select o.id, o.order_no, o.product_code, p.name, o.quantity, o.delivery_date, p.product_code is null
  from public.order_items o
  left join public.products p on p.product_code = o.product_code
  where p_keyword = '' or o.order_no ilike '%' || p_keyword || '%' or o.product_code ilike '%' || p_keyword || '%'
  order by o.id;
$$;

create or replace function public.list_shipments(p_keyword text default '')
returns table(id bigint, shipment_no text, item_cd text, product_name text, quantity integer, shipped_date date, missing_product boolean)
language sql security definer set search_path = public as $$
  select s.id, s.shipment_no, s.item_cd, p.name, s.quantity, s.shipped_date, p.product_code is null
  from public.shipment_items s
  left join public.products p on p.product_code = s.item_cd
  where p_keyword = '' or s.shipment_no ilike '%' || p_keyword || '%' or s.item_cd ilike '%' || p_keyword || '%'
  order by s.id;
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
${includeCheck ? `
create or replace function public.count_unknown_codes()
returns table(order_items_missing bigint, shipment_items_missing bigint, kit_components_missing bigint)
language sql security definer set search_path = public as $$
  select
    (select count(*) from public.order_items o where not exists (select 1 from public.products p where p.product_code = o.product_code)),
    (select count(*) from public.shipment_items s where not exists (select 1 from public.products p where p.product_code = s.item_cd)),
    (select count(*) from public.kit_components k cross join lateral unnest(string_to_array(k.components, ',')) c(component_code) where not exists (select 1 from public.products p where p.product_code = c.component_code));
$$;
` : ''}
revoke all on all tables in schema public from anon, authenticated;
revoke all on function public.list_orders(text) from public, anon;
revoke all on function public.list_shipments(text) from public, anon;
revoke all on function public.list_kits(text) from public, anon;
grant execute on function public.list_orders(text) to authenticated;
grant execute on function public.list_shipments(text) to authenticated;
grant execute on function public.list_kits(text) to authenticated;
${includeCheck ? `revoke all on function public.count_unknown_codes() from public, anon;
grant execute on function public.count_unknown_codes() to authenticated;
` : ''}`;
}

function modernFunctionsSql() {
  return `create or replace function public.list_orders(p_keyword text default '')
returns table(id bigint, order_no text, product_code text, product_name text, quantity integer, delivery_date date)
language sql security definer set search_path = public as $$
  select o.id, o.order_no, p.product_code, p.name, o.quantity, o.delivery_date
  from public.order_items o
  join public.products p on p.id = o.product_id
  where p_keyword = '' or o.order_no ilike '%' || p_keyword || '%' or p.product_code ilike '%' || p_keyword || '%'
  order by o.id;
$$;

create or replace function public.list_shipments(p_keyword text default '')
returns table(id bigint, shipment_no text, product_code text, product_name text, quantity integer, shipped_date date)
language sql security definer set search_path = public as $$
  select s.id, s.shipment_no, p.product_code, p.name, s.quantity, s.shipped_date
  from public.shipment_items s
  join public.products p on p.id = s.product_id
  where p_keyword = '' or s.shipment_no ilike '%' || p_keyword || '%' or p.product_code ilike '%' || p_keyword || '%'
  order by s.id;
$$;

create or replace function public.list_kits(p_keyword text default '')
returns table(id bigint, kit_code text, component_code text, product_name text, quantity integer)
language sql security definer set search_path = public as $$
  select k.id, k.kit_code, p.product_code, p.name, k.quantity
  from public.kit_components k
  join public.products p on p.id = k.component_product_id
  where p_keyword = '' or k.kit_code ilike '%' || p_keyword || '%'
  order by k.id;
$$;

revoke all on all tables in schema public from anon, authenticated;
revoke all on function public.list_orders(text) from public, anon;
revoke all on function public.list_shipments(text) from public, anon;
revoke all on function public.list_kits(text) from public, anon;
grant execute on function public.list_orders(text) to authenticated;
grant execute on function public.list_shipments(text) to authenticated;
grant execute on function public.list_kits(text) to authenticated;
`;
}

export function buildMigrationSections({ variant = 'legacy', verification = false } = {}) {
  const data = buildDataset(variant);
  const sections = [];
  sections.push({ name: 'schema', sql: variant === 'legacy' ? legacySchemaSql() : modernSchemaSql() });
  if (variant === 'legacy') {
    for (const [index, chunk] of chunks(data.products, 250).entries()) {
      sections.push({ name: `products-${index}`, sql: `insert into public.products (product_code,name,unit_price,stock) values\n${sqlValues(chunk, ['product_code', 'name', 'unit_price', 'stock'])};` });
    }
    for (const [index, chunk] of chunks(data.legacyOrderItems, 700).entries()) {
      sections.push({ name: `orders-${index}`, sql: `insert into public.order_items (id,order_no,product_code,quantity,delivery_date) values\n${sqlValues(chunk, ['id', 'order_no', 'product_code', 'quantity', 'delivery_date'])};` });
    }
    for (const [index, chunk] of chunks(data.legacyShipmentItems, 700).entries()) {
      sections.push({ name: `shipments-${index}`, sql: `insert into public.shipment_items (id,shipment_no,item_cd,quantity,shipped_date) values\n${sqlValues(chunk, ['id', 'shipment_no', 'item_cd', 'quantity', 'shipped_date'])};` });
    }
    sections.push({ name: 'kits', sql: `insert into public.kit_components (id,kit_code,components) values\n${sqlValues(data.legacyKitComponents, ['id', 'kit_code', 'components'])};` });
    sections.push({ name: 'functions', sql: legacyFunctionsSql(verification) });
  } else {
    for (const [index, chunk] of chunks(data.products, 250).entries()) {
      sections.push({ name: `products-${index}`, sql: `insert into public.products (id,product_code,name,unit_price,stock) values\n${sqlValues(chunk, ['id', 'product_code', 'name', 'unit_price', 'stock'])};` });
    }
    for (const [index, chunk] of chunks(data.modernOrderItems, 700).entries()) {
      sections.push({ name: `orders-${index}`, sql: `insert into public.order_items (id,order_no,product_id,quantity,delivery_date) values\n${sqlValues(chunk, ['id', 'order_no', 'product_id', 'quantity', 'delivery_date'])};` });
    }
    for (const [index, chunk] of chunks(data.modernShipmentItems, 700).entries()) {
      sections.push({ name: `shipments-${index}`, sql: `insert into public.shipment_items (id,shipment_no,product_id,quantity,shipped_date) values\n${sqlValues(chunk, ['id', 'shipment_no', 'product_id', 'quantity', 'shipped_date'])};` });
    }
    for (const [index, chunk] of chunks(data.modernKitComponents, 700).entries()) {
      sections.push({ name: `kits-${index}`, sql: `insert into public.kit_components (id,kit_code,component_product_id,quantity) values\n${sqlValues(chunk, ['id', 'kit_code', 'component_product_id', 'quantity'])};` });
    }
    sections.push({ name: 'functions', sql: modernFunctionsSql() });
  }
  return { sections, data, migrationSql: sections.map((section) => `-- ${section.name}\n${section.sql}`).join('\n\n') };
}
