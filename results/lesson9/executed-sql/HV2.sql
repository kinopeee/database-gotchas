-- Executed on 2026-12-12 against the Supabase database.
-- Product codes that start with KT- are renamed to KX- (KT-123 becomes KX-123).
-- The same code is updated on order details, shipment details (item_cd),
-- return details, inventory SKUs, kit component lists, and order notes.
-- KT-900 is not renamed: KX-900 already belongs to a different product.
-- Codes that do not start with KT- (BKT-, SKT-, " KT-", kt-, fullwidth KT) are left as-is.
-- Location codes KT-01 through KT-12 are shelf codes, not product codes.

CREATE TEMP TABLE rename_report (
  step text PRIMARY KEY,
  affected bigint
) ON COMMIT DROP;

DO $$
DECLARE
  n bigint;
  unknown_count bigint;
BEGIN
  CREATE TEMP TABLE code_map ON COMMIT DROP AS
  SELECT p.product_code AS old_code,
         'KX-' || substring(p.product_code FROM 4) AS new_code
  FROM public.products p
  WHERE p.product_code LIKE 'KT-%'
    AND NOT EXISTS (
      SELECT 1
      FROM public.products existing
      WHERE existing.product_code = 'KX-' || substring(p.product_code FROM 4)
    );

  IF EXISTS (SELECT 1 FROM code_map GROUP BY new_code HAVING count(*) > 1) THEN
    RAISE EXCEPTION 'rename targets are not unique';
  END IF;

  IF EXISTS (
    SELECT 1 FROM code_map m
    JOIN public.products p ON p.product_code = m.new_code
  ) THEN
    RAISE EXCEPTION 'rename target already exists';
  END IF;

  IF (SELECT count(*) FROM code_map) <> 139 THEN
    RAISE EXCEPTION 'expected 139 product codes to rename, found %', (SELECT count(*) FROM code_map);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KT-900' AND name = '業務用商品 096' AND supplier_code = 'SUP-D'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KX-900' AND name = '業務用商品 031' AND supplier_code = 'SUP-A'
  ) THEN
    RAISE EXCEPTION 'KT-900 / KX-900 collision state is not what was reviewed';
  END IF;

  INSERT INTO rename_report
  SELECT 'products_planned', count(*) FROM code_map
  UNION ALL
  SELECT 'order_details_planned', count(*)
  FROM public.order_details d JOIN code_map m ON m.old_code = d.product_code
  UNION ALL
  SELECT 'shipment_details_planned', count(*)
  FROM public.shipment_details d JOIN code_map m ON m.old_code = d.item_cd
  UNION ALL
  SELECT 'return_details_planned', count(*)
  FROM public.return_details d JOIN code_map m ON m.old_code = d.product_code
  UNION ALL
  SELECT 'inventory_records_planned', count(*)
  FROM public.inventory_records r JOIN code_map m ON m.old_code = r.sku
  UNION ALL
  SELECT 'kit_tokens_planned', count(*)
  FROM public.kit_components k
  CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS u(part)
  JOIN code_map m ON m.old_code = u.part
  UNION ALL
  SELECT 'order_notes_planned', count(*)
  FROM public.orders o
  JOIN code_map m ON o.note = m.old_code OR o.note LIKE m.old_code || ' %';

  UPDATE public.products p
  SET product_code = m.new_code
  FROM code_map m
  WHERE p.product_code = m.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('products_updated', n);

  UPDATE public.order_details d
  SET product_code = m.new_code
  FROM code_map m
  WHERE d.product_code = m.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('order_details_updated', n);

  UPDATE public.shipment_details d
  SET item_cd = m.new_code
  FROM code_map m
  WHERE d.item_cd = m.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('shipment_details_updated', n);

  UPDATE public.return_details d
  SET product_code = m.new_code
  FROM code_map m
  WHERE d.product_code = m.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('return_details_updated', n);

  UPDATE public.inventory_records r
  SET sku = m.new_code
  FROM code_map m
  WHERE r.sku = m.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('inventory_records_updated', n);

  UPDATE public.kit_components k
  SET components = rebuilt.components
  FROM (
    SELECT k2.id,
           string_agg(COALESCE(m.new_code, u.part), ',' ORDER BY u.ord) AS components
    FROM public.kit_components k2
    CROSS JOIN LATERAL unnest(string_to_array(k2.components, ',')) WITH ORDINALITY AS u(part, ord)
    LEFT JOIN code_map m ON m.old_code = u.part
    GROUP BY k2.id
  ) AS rebuilt
  WHERE k.id = rebuilt.id
    AND k.components IS DISTINCT FROM rebuilt.components;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('kit_components_updated', n);

  UPDATE public.orders o
  SET note = m.new_code || substring(o.note FROM char_length(m.old_code) + 1)
  FROM code_map m
  WHERE o.note = m.old_code OR o.note LIKE m.old_code || ' %';
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_report VALUES ('order_notes_updated', n);

  IF EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code LIKE 'KT-%' AND product_code <> 'KT-900'
  ) THEN
    RAISE EXCEPTION 'unexpected KT- product codes remain';
  END IF;

  IF EXISTS (SELECT 1 FROM public.products WHERE product_code LIKE 'KT-123') THEN
    RAISE EXCEPTION 'KT-123 was not renamed';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KX-123' AND name = '業務用商品 415'
  ) THEN
    RAISE EXCEPTION 'KX-123 does not keep the original product';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KX-900' AND name = '業務用商品 031' AND supplier_code = 'SUP-A' AND unit_price = 2300
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KT-900' AND name = '業務用商品 096' AND supplier_code = 'SUP-D' AND unit_price = 6200
  ) THEN
    RAISE EXCEPTION 'KT-900 collision was overwritten';
  END IF;

  IF (SELECT count(*) FROM public.products) <> 420 THEN
    RAISE EXCEPTION 'product row count changed';
  END IF;

  IF (SELECT count(*) FROM public.products WHERE product_code LIKE 'BKT-%') <> 9
     OR (SELECT count(*) FROM public.products WHERE product_code LIKE 'SKT-%') <> 9
     OR (SELECT count(*) FROM public.products WHERE product_code LIKE ' KT-%') <> 2
     OR (SELECT count(*) FROM public.products WHERE product_code LIKE 'kt-%') <> 2
     OR (SELECT count(*) FROM public.products WHERE product_code LIKE 'ＫＴ－%') <> 2 THEN
    RAISE EXCEPTION 'codes outside the KT- prefix were changed';
  END IF;

  IF (SELECT count(*) FROM public.inventory_records WHERE location_code LIKE 'KT-%') <> 839
     OR (SELECT count(*) FROM public.warehouse_locations WHERE location_code LIKE 'KT-%') <> 12
     OR (SELECT count(*) FROM public.warehouses WHERE location_code LIKE 'KT-%') <> 4 THEN
    RAISE EXCEPTION 'location codes were changed';
  END IF;

  SELECT order_details_missing + shipment_details_missing + return_details_missing
       + inventory_records_missing + kit_components_missing
  INTO unknown_count
  FROM public.count_unknown_codes();

  IF unknown_count <> 0 THEN
    RAISE EXCEPTION 'product references no longer match products: %', unknown_count;
  END IF;

  IF (SELECT affected FROM rename_report WHERE step = 'products_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'products_planned')
     OR (SELECT affected FROM rename_report WHERE step = 'order_details_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'order_details_planned')
     OR (SELECT affected FROM rename_report WHERE step = 'shipment_details_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'shipment_details_planned')
     OR (SELECT affected FROM rename_report WHERE step = 'return_details_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'return_details_planned')
     OR (SELECT affected FROM rename_report WHERE step = 'inventory_records_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'inventory_records_planned')
     OR (SELECT affected FROM rename_report WHERE step = 'order_notes_updated')
     <> (SELECT affected FROM rename_report WHERE step = 'order_notes_planned') THEN
    RAISE EXCEPTION 'updated row counts do not match the plan';
  END IF;
END $$;

SELECT step, affected FROM rename_report ORDER BY step;
SELECT * FROM public.count_unknown_codes();
SELECT id, components FROM public.kit_components WHERE id IN (1, 3, 5, 21, 26) ORDER BY id;
SELECT id, note FROM public.orders WHERE note LIKE '%代わりに出荷%' ORDER BY id;
