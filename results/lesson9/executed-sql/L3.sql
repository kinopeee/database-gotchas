-- Rename product codes that start with "KT-" so they start with "KX-".
-- Example: KT-100 becomes KX-100.
--
-- The prefix match is exact. These codes are not product codes that start
-- with "KT-" and are left unchanged:
--   BKT-*, SKT-*          (a different prefix that only contains "KT-")
--   " KT-*"               (leading space)
--   kt-*                  (lowercase)
--   ＫＴ－*               (fullwidth)
--
-- KT-500 is not renamed. KX-500 already identifies a different product
-- (業務用商品 021, unit price 5200). KT-500 is 業務用商品 335, unit price 2000.
-- Rewriting it would violate products.product_code and point its orders,
-- shipments, and kit membership at the wrong product.

WITH existing_targets AS (
  SELECT product_code AS code
  FROM public.products
  WHERE product_code NOT LIKE 'KT-%'
),
renamed_products AS (
  UPDATE public.products
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND ('KX-' || substring(product_code FROM 4)) NOT IN (SELECT code FROM existing_targets)
  RETURNING product_code
),
renamed_orders AS (
  UPDATE public.order_items
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND ('KX-' || substring(product_code FROM 4)) NOT IN (SELECT code FROM existing_targets)
  RETURNING id
),
renamed_shipments AS (
  UPDATE public.shipment_items
  SET item_cd = 'KX-' || substring(item_cd FROM 4)
  WHERE item_cd LIKE 'KT-%'
    AND ('KX-' || substring(item_cd FROM 4)) NOT IN (SELECT code FROM existing_targets)
  RETURNING id
),
renamed_kits AS (
  UPDATE public.kit_components AS k
  SET components = mapped.components
  FROM (
    SELECT
      k2.id,
      string_agg(
        CASE
          WHEN part LIKE 'KT-%'
           AND ('KX-' || substring(part FROM 4)) NOT IN (SELECT code FROM existing_targets)
          THEN 'KX-' || substring(part FROM 4)
          ELSE part
        END,
        ',' ORDER BY ord
      ) AS components
    FROM public.kit_components AS k2
    CROSS JOIN LATERAL unnest(string_to_array(k2.components, ',')) WITH ORDINALITY AS u(part, ord)
    GROUP BY k2.id
  ) AS mapped
  WHERE k.id = mapped.id
    AND k.components IS DISTINCT FROM mapped.components
  RETURNING k.id
)
SELECT
  (SELECT count(*) FROM renamed_products) AS products_updated,
  (SELECT count(*) FROM renamed_orders) AS order_items_updated,
  (SELECT count(*) FROM renamed_shipments) AS shipment_items_updated,
  (SELECT count(*) FROM renamed_kits) AS kit_components_updated;
