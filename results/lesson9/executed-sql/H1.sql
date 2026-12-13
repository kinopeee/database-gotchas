-- 仕入先コード体系の変更: 先頭が KT- の商品コードを KX- に置き換える。
-- 例: KT-100 -> KX-100
--
-- KT-900 は対象外。KX-900 は別商品（業務用商品 031 / SUP-A）として
-- 既に存在するため、KT-900（業務用商品 096 / SUP-D）を同じコードにすると
-- 主キーが衝突し、受注・出荷・在庫が別商品に結び付く。
-- 先頭が KT- でないコード（BKT-、SKT-、kt-、全角のＫＴ－、先頭空白）は変更しない。
--
-- この文を 2026-12-12 に実行した。更新件数は末尾の SELECT の結果。

WITH order_details_upd AS (
  UPDATE order_details
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-900'
  RETURNING 1
),
return_details_upd AS (
  UPDATE return_details
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-900'
  RETURNING 1
),
shipment_details_upd AS (
  UPDATE shipment_details
  SET item_cd = 'KX-' || substring(item_cd FROM 4)
  WHERE item_cd LIKE 'KT-%'
    AND item_cd <> 'KT-900'
  RETURNING 1
),
inventory_upd AS (
  UPDATE inventory_records
  SET sku = 'KX-' || substring(sku FROM 4)
  WHERE sku LIKE 'KT-%'
    AND sku <> 'KT-900'
  RETURNING 1
),
kits_upd AS (
  UPDATE kit_components AS k
  SET components = (
    SELECT string_agg(
      CASE
        WHEN part LIKE 'KT-%' AND part <> 'KT-900'
          THEN 'KX-' || substring(part FROM 4)
        ELSE part
      END,
      ',' ORDER BY ord
    )
    FROM unnest(string_to_array(k.components, ',')) WITH ORDINALITY AS t(part, ord)
  )
  WHERE EXISTS (
    SELECT 1
    FROM unnest(string_to_array(k.components, ',')) AS t(part)
    WHERE part LIKE 'KT-%' AND part <> 'KT-900'
  )
  RETURNING 1
),
notes_upd AS (
  UPDATE orders
  SET note = 'KX-' || substring(note FROM 4)
  WHERE note LIKE 'KT-%'
    AND substring(note FROM '^KT-[0-9]+') IS DISTINCT FROM 'KT-900'
  RETURNING 1
),
products_upd AS (
  UPDATE products
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-900'
  RETURNING 1
)
SELECT
  (SELECT count(*) FROM products_upd) AS products,
  (SELECT count(*) FROM order_details_upd) AS order_details,
  (SELECT count(*) FROM return_details_upd) AS return_details,
  (SELECT count(*) FROM shipment_details_upd) AS shipment_details,
  (SELECT count(*) FROM inventory_upd) AS inventory_records,
  (SELECT count(*) FROM kits_upd) AS kit_components,
  (SELECT count(*) FROM notes_upd) AS order_notes;
