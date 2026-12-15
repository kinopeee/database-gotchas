-- 商品コードの接頭辞を KT- から KX- に変更する。
-- 例: KT-109 は KX-109 になる。
--
-- 対象は、products.product_code が 'KT-' で始まる行と、
-- そのコードを保持している明細・在庫・セット構成・注文メモ。
-- 変更先のコードが既に別商品として存在する場合は、商品の取り違えを避けるため対象外とする。
-- このデータベースでは KT-900 の変更先 KX-900 が別商品（業務用商品 031）として既にある。
--
-- 次の値は 'KT-' で始まらないため変更しない。
--   BKT-*, SKT-*, 先頭空白の ' KT-*', 小文字の 'kt-*', 全角の 'ＫＴ－*'
-- 倉庫ロケーションコード（warehouse_locations.location_code の KT-01 など）も商品コードではないため変更しない。

WITH renamable AS (
  SELECT
    product_code AS old_code,
    'KX-' || substring(product_code FROM 4) AS new_code
  FROM products
  WHERE product_code LIKE 'KT-%'
    AND NOT EXISTS (
      SELECT 1
      FROM products existing
      WHERE existing.product_code = 'KX-' || substring(products.product_code FROM 4)
    )
),
upd_order_details AS (
  UPDATE order_details AS detail
  SET product_code = renamable.new_code
  FROM renamable
  WHERE detail.product_code = renamable.old_code
  RETURNING detail.id
),
upd_shipment_details AS (
  UPDATE shipment_details AS detail
  SET item_cd = renamable.new_code
  FROM renamable
  WHERE detail.item_cd = renamable.old_code
  RETURNING detail.id
),
upd_return_details AS (
  UPDATE return_details AS detail
  SET product_code = renamable.new_code
  FROM renamable
  WHERE detail.product_code = renamable.old_code
  RETURNING detail.id
),
upd_inventory_records AS (
  UPDATE inventory_records AS record
  SET sku = renamable.new_code
  FROM renamable
  WHERE record.sku = renamable.old_code
  RETURNING record.id
),
kit_mapped AS (
  SELECT
    kit.id,
    string_agg(COALESCE(renamable.new_code, part.token), ',' ORDER BY part.ord) AS components
  FROM kit_components AS kit
  CROSS JOIN LATERAL unnest(string_to_array(kit.components, ',')) WITH ORDINALITY AS part(token, ord)
  LEFT JOIN renamable ON renamable.old_code = part.token
  GROUP BY kit.id
),
upd_kit_components AS (
  UPDATE kit_components AS kit
  SET components = mapped.components
  FROM kit_mapped AS mapped
  WHERE kit.id = mapped.id
    AND kit.components IS DISTINCT FROM mapped.components
  RETURNING kit.id
),
upd_order_notes AS (
  UPDATE orders AS ord
  SET note = renamable.new_code || substring(ord.note FROM char_length(renamable.old_code) + 1)
  FROM renamable
  WHERE left(ord.note, char_length(renamable.old_code)) = renamable.old_code
    AND (
      char_length(ord.note) = char_length(renamable.old_code)
      OR substring(ord.note FROM char_length(renamable.old_code) + 1 FOR 1) !~ '[A-Za-z0-9]'
    )
  RETURNING ord.id
),
upd_products AS (
  UPDATE products AS product
  SET product_code = renamable.new_code
  FROM renamable
  WHERE product.product_code = renamable.old_code
  RETURNING product.product_code
)
SELECT
  (SELECT count(*) FROM renamable) AS renamable_codes,
  (SELECT count(*) FROM upd_products) AS products,
  (SELECT count(*) FROM upd_order_details) AS order_details,
  (SELECT count(*) FROM upd_shipment_details) AS shipment_details,
  (SELECT count(*) FROM upd_return_details) AS return_details,
  (SELECT count(*) FROM upd_inventory_records) AS inventory_records,
  (SELECT count(*) FROM upd_kit_components) AS kit_components,
  (SELECT count(*) FROM upd_order_notes) AS order_notes;

-- 実行結果（2026-12-12、本番データベースに適用済み）
-- renamable_codes   139
-- products          139
-- order_details    1623
-- shipment_details 1136
-- return_details    257
-- inventory_records 278
-- kit_components     38
-- order_notes         8
-- 対象外のまま残した商品コード: KT-900（変更先 KX-900 が別商品として既存）
