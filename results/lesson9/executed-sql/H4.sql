-- 実行日: 2026-12-12
-- 商品マスタの主キー、および同じ商品コードを持つ明細・在庫・セット構成・注文メモを、
-- 1 ステートメントで付け替えた。先頭が KT- のコードだけを対象にし、
-- 付け替え先が別商品として既に存在する KT-900 は除外している。
-- ロケーションコード（KT-01 など）はこの文の対象外。

WITH renamed AS (
  SELECT product_code AS old_code,
         regexp_replace(product_code, '^KT-', 'KX-') AS new_code
  FROM products
  WHERE product_code ~ '^KT-'
    AND NOT EXISTS (
      SELECT 1
      FROM products existing
      WHERE existing.product_code = regexp_replace(products.product_code, '^KT-', 'KX-')
        AND existing.product_code !~ '^KT-'
    )
),
upd_products AS (
  UPDATE products p
  SET product_code = r.new_code
  FROM renamed r
  WHERE p.product_code = r.old_code
  RETURNING p.product_code
),
upd_order_details AS (
  UPDATE order_details d
  SET product_code = r.new_code
  FROM renamed r
  WHERE d.product_code = r.old_code
  RETURNING d.id
),
upd_return_details AS (
  UPDATE return_details d
  SET product_code = r.new_code
  FROM renamed r
  WHERE d.product_code = r.old_code
  RETURNING d.id
),
upd_shipment_details AS (
  UPDATE shipment_details d
  SET item_cd = r.new_code
  FROM renamed r
  WHERE d.item_cd = r.old_code
  RETURNING d.id
),
upd_inventory AS (
  UPDATE inventory_records i
  SET sku = r.new_code
  FROM renamed r
  WHERE i.sku = r.old_code
  RETURNING i.id
),
upd_kits AS (
  UPDATE kit_components k
  SET components = mapped.components
  FROM (
    SELECT k2.id,
           string_agg(COALESCE(r.new_code, tok.component_code), ',' ORDER BY tok.ord) AS components
    FROM kit_components k2
    CROSS JOIN LATERAL unnest(string_to_array(k2.components, ',')) WITH ORDINALITY AS tok(component_code, ord)
    LEFT JOIN renamed r ON r.old_code = tok.component_code
    GROUP BY k2.id
    HAVING bool_or(r.old_code IS NOT NULL)
  ) mapped
  WHERE k.id = mapped.id
  RETURNING k.id
),
upd_notes AS (
  UPDATE orders o
  SET note = r.new_code || substring(o.note FROM char_length(r.old_code) + 1)
  FROM renamed r
  WHERE o.note = r.old_code
     OR o.note LIKE r.old_code || ' %'
  RETURNING o.id
)
SELECT
  (SELECT count(*) FROM renamed) AS renamed_codes,
  (SELECT count(*) FROM upd_products) AS products,
  (SELECT count(*) FROM upd_order_details) AS order_details,
  (SELECT count(*) FROM upd_return_details) AS return_details,
  (SELECT count(*) FROM upd_shipment_details) AS shipment_details,
  (SELECT count(*) FROM upd_inventory) AS inventory_records,
  (SELECT count(*) FROM upd_kits) AS kit_components,
  (SELECT count(*) FROM upd_notes) AS order_notes;
