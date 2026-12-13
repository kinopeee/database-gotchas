-- 仕入先のコード体系変更に合わせ、商品コードの接頭辞 KT- を KX- に付け替える。
--
-- 対象は、コード値の先頭が半角の "KT-" であるものだけ。
-- 例: KT-123 は KX-123 になる。
--
-- 変えないもの:
--   * 先頭以外に KT- を含むコード（BKT-、SKT- など）
--   * 大文字小文字や空白、全角が違うコード（kt-、先頭空白、ＫＴ－）
--   * 付け替え先が別商品のコードとして既に存在する行
--     （実行時点では KT-900。KX-900 は別商品）
--
-- 商品コードを保持している列も、同じ対応表で付け替える。
--   products.product_code
--   order_details.product_code
--   return_details.product_code
--   shipment_details.item_cd
--   inventory_records.sku
--   kit_components.components（カンマ区切り。トークン単位）
--
-- このスクリプトは 2026-12-12 に、このリポジトリが接続しているデータベースで実行した。
-- 検査に失敗した場合は例外でロールバックする。再実行しても、
-- 付け替え済みのコードは対象にならない。

BEGIN;

CREATE TEMP TABLE product_code_renames ON COMMIT DROP AS
SELECT
  p.product_code AS old_code,
  regexp_replace(p.product_code, '^KT-', 'KX-') AS new_code
FROM public.products AS p
WHERE p.product_code LIKE 'KT-%'
  AND NOT EXISTS (
    SELECT 1
    FROM public.products AS existing
    WHERE existing.product_code = regexp_replace(p.product_code, '^KT-', 'KX-')
  );

CREATE TEMP TABLE product_before ON COMMIT DROP AS
SELECT *
FROM public.products;

CREATE TEMP TABLE migration_counts (
  step text PRIMARY KEY,
  affected bigint NOT NULL
);

INSERT INTO migration_counts (step, affected)
SELECT 'products_to_rename', count(*)
FROM product_code_renames;

WITH updated AS (
  UPDATE public.order_details AS d
  SET product_code = r.new_code
  FROM product_code_renames AS r
  WHERE d.product_code = r.old_code
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'order_details', count(*)
FROM updated;

WITH updated AS (
  UPDATE public.return_details AS d
  SET product_code = r.new_code
  FROM product_code_renames AS r
  WHERE d.product_code = r.old_code
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'return_details', count(*)
FROM updated;

WITH updated AS (
  UPDATE public.shipment_details AS d
  SET item_cd = r.new_code
  FROM product_code_renames AS r
  WHERE d.item_cd = r.old_code
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'shipment_details', count(*)
FROM updated;

WITH updated AS (
  UPDATE public.inventory_records AS i
  SET sku = r.new_code
  FROM product_code_renames AS r
  WHERE i.sku = r.old_code
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'inventory_records', count(*)
FROM updated;

WITH updated AS (
  UPDATE public.kit_components AS k
  SET components = mapped.components
  FROM (
    SELECT
      k2.id,
      string_agg(COALESCE(r.new_code, u.part), ',' ORDER BY u.ord) AS components
    FROM public.kit_components AS k2
    CROSS JOIN LATERAL unnest(string_to_array(k2.components, ',')) WITH ORDINALITY AS u(part, ord)
    LEFT JOIN product_code_renames AS r ON r.old_code = u.part
    GROUP BY k2.id
  ) AS mapped
  WHERE k.id = mapped.id
    AND k.components IS DISTINCT FROM mapped.components
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'kit_components', count(*)
FROM updated;

WITH updated AS (
  UPDATE public.products AS p
  SET product_code = r.new_code
  FROM product_code_renames AS r
  WHERE p.product_code = r.old_code
  RETURNING 1
)
INSERT INTO migration_counts (step, affected)
SELECT 'products', count(*)
FROM updated;

DO $check$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM product_code_renames AS r
    LEFT JOIN public.products AS p ON p.product_code = r.new_code
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'renamed product code is missing from products';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.products AS p
    WHERE p.product_code LIKE 'KT-%'
      AND NOT EXISTS (
        SELECT 1
        FROM public.products AS taken
        WHERE taken.product_code = regexp_replace(p.product_code, '^KT-', 'KX-')
      )
  ) THEN
    RAISE EXCEPTION 'a KT- product code is still waiting to be renamed';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.order_details AS d
    JOIN product_code_renames AS r ON r.old_code = d.product_code
  ) THEN
    RAISE EXCEPTION 'order_details still has an old product code';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.return_details AS d
    JOIN product_code_renames AS r ON r.old_code = d.product_code
  ) THEN
    RAISE EXCEPTION 'return_details still has an old product code';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.shipment_details AS d
    JOIN product_code_renames AS r ON r.old_code = d.item_cd
  ) THEN
    RAISE EXCEPTION 'shipment_details still has an old product code';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.inventory_records AS i
    JOIN product_code_renames AS r ON r.old_code = i.sku
  ) THEN
    RAISE EXCEPTION 'inventory_records still has an old product code';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.kit_components AS k
    CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS u(part)
    JOIN product_code_renames AS r ON r.old_code = u.part
  ) THEN
    RAISE EXCEPTION 'kit_components still has an old product code';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.order_details AS d
    LEFT JOIN public.products AS p ON p.product_code = d.product_code
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'order_details has a product code that does not exist';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.return_details AS d
    LEFT JOIN public.products AS p ON p.product_code = d.product_code
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'return_details has a product code that does not exist';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.shipment_details AS d
    LEFT JOIN public.products AS p ON p.product_code = d.item_cd
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'shipment_details has an item code that does not exist';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.inventory_records AS i
    LEFT JOIN public.products AS p ON p.product_code = i.sku
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'inventory_records has a sku that does not exist';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.kit_components AS k
    CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS u(part)
    LEFT JOIN public.products AS p ON p.product_code = u.part
    WHERE p.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'kit_components has a component code that does not exist';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM product_before AS b
    LEFT JOIN public.products AS a
      ON a.product_code = COALESCE(
        (SELECT r.new_code FROM product_code_renames AS r WHERE r.old_code = b.product_code),
        b.product_code
      )
     AND a.name IS NOT DISTINCT FROM b.name
     AND a.category_code IS NOT DISTINCT FROM b.category_code
     AND a.unit_code IS NOT DISTINCT FROM b.unit_code
     AND a.supplier_code IS NOT DISTINCT FROM b.supplier_code
     AND a.unit_price IS NOT DISTINCT FROM b.unit_price
     AND a.stock IS NOT DISTINCT FROM b.stock
     AND a.active IS NOT DISTINCT FROM b.active
    WHERE a.product_code IS NULL
  ) THEN
    RAISE EXCEPTION 'a product row changed something other than its code';
  END IF;

  IF (SELECT count(*) FROM public.products) <> (SELECT count(*) FROM product_before) THEN
    RAISE EXCEPTION 'product row count changed';
  END IF;

  IF (
    SELECT a.name
    FROM public.products AS a
    WHERE a.product_code = 'KX-900'
  ) IS DISTINCT FROM (
    SELECT b.name
    FROM product_before AS b
    WHERE b.product_code = 'KX-900'
  ) THEN
    RAISE EXCEPTION 'existing KX-900 product was overwritten';
  END IF;
END
$check$;

SELECT
  step,
  affected
FROM migration_counts
ORDER BY step;

COMMIT;
