-- Applied once to the Supabase database on 2026-12-12.
-- Product codes that start with KT- are renamed to KX- (KT-109 becomes KX-109).
-- KT-900 is not renamed: KX-900 is already a different product.
-- Re-running this script fails the KT-109 pre-check and rolls back.

BEGIN;

DROP FUNCTION IF EXISTS public._tmp_scan_kt();

CREATE TEMP TABLE product_code_rename (
  old_code text PRIMARY KEY,
  new_code text NOT NULL UNIQUE
);

CREATE TEMP TABLE rename_stats (
  step text PRIMARY KEY,
  affected bigint NOT NULL
);

INSERT INTO product_code_rename (old_code, new_code)
SELECT p.product_code, regexp_replace(p.product_code, '^KT-', 'KX-')
FROM public.products AS p
WHERE p.product_code LIKE 'KT-%'
  AND NOT EXISTS (
    SELECT 1
    FROM public.products AS existing
    WHERE existing.product_code = regexp_replace(p.product_code, '^KT-', 'KX-')
  );

DO $$
DECLARE
  n bigint;
  unknown_total bigint;
  name_109 text;
  kx900_name text;
  kt900_name text;
  bkt_before bigint;
  skt_before bigint;
  spaced_before bigint;
  lower_before bigint;
  loc_kt_before bigint;
  loc_kx_before bigint;
BEGIN
  SELECT name INTO name_109 FROM public.products WHERE product_code = 'KT-109';
  SELECT name INTO kx900_name FROM public.products WHERE product_code = 'KX-900';
  SELECT name INTO kt900_name FROM public.products WHERE product_code = 'KT-900';
  SELECT count(*) INTO bkt_before FROM public.products WHERE product_code LIKE 'BKT-%';
  SELECT count(*) INTO skt_before FROM public.products WHERE product_code LIKE 'SKT-%';
  SELECT count(*) INTO spaced_before FROM public.products WHERE product_code IN (' KT-451', ' KT-512');
  SELECT count(*) INTO lower_before FROM public.products WHERE product_code IN ('kt-205', 'kt-287');
  SELECT count(*) FILTER (WHERE location_code LIKE 'KT-%'),
         count(*) FILTER (WHERE location_code LIKE 'KX-%')
    INTO loc_kt_before, loc_kx_before
  FROM public.warehouse_locations;

  IF kt900_name IS NULL OR kx900_name IS NULL THEN
    RAISE EXCEPTION 'KT-900 and KX-900 must both exist before the rename';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM product_code_rename WHERE old_code = 'KT-109') THEN
    RAISE EXCEPTION 'KT-109 was not included in the rename set';
  END IF;
  IF EXISTS (SELECT 1 FROM product_code_rename WHERE old_code = 'KT-900' OR new_code = 'KX-900') THEN
    RAISE EXCEPTION 'KT-900 was included even though KX-900 already exists';
  END IF;

  UPDATE public.orders AS o
  SET note = r.new_code || substring(o.note FROM char_length(r.old_code) + 1)
  FROM product_code_rename AS r
  WHERE split_part(o.note, ' ', 1) = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('orders.note', n);

  UPDATE public.order_details AS d
  SET product_code = r.new_code
  FROM product_code_rename AS r
  WHERE d.product_code = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('order_details.product_code', n);

  UPDATE public.shipment_details AS d
  SET item_cd = r.new_code
  FROM product_code_rename AS r
  WHERE d.item_cd = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('shipment_details.item_cd', n);

  UPDATE public.return_details AS d
  SET product_code = r.new_code
  FROM product_code_rename AS r
  WHERE d.product_code = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('return_details.product_code', n);

  UPDATE public.inventory_records AS i
  SET sku = r.new_code
  FROM product_code_rename AS r
  WHERE i.sku = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('inventory_records.sku', n);

  UPDATE public.kit_components AS k
  SET components = mapped.components
  FROM (
    SELECT
      src.id,
      (
        SELECT string_agg(COALESCE(r.new_code, u.part), ',' ORDER BY u.ord)
        FROM unnest(string_to_array(src.components, ',')) WITH ORDINALITY AS u(part, ord)
        LEFT JOIN product_code_rename AS r ON r.old_code = u.part
      ) AS components
    FROM public.kit_components AS src
  ) AS mapped
  WHERE k.id = mapped.id
    AND k.components IS DISTINCT FROM mapped.components;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('kit_components.components', n);

  UPDATE public.products AS p
  SET product_code = r.new_code
  FROM product_code_rename AS r
  WHERE p.product_code = r.old_code;
  GET DIAGNOSTICS n = ROW_COUNT;
  INSERT INTO rename_stats VALUES ('products.product_code', n);

  SELECT COALESCE(order_details_missing, 0)
       + COALESCE(shipment_details_missing, 0)
       + COALESCE(return_details_missing, 0)
       + COALESCE(inventory_records_missing, 0)
       + COALESCE(kit_components_missing, 0)
    INTO unknown_total
  FROM public.count_unknown_codes();
  IF unknown_total <> 0 THEN
    RAISE EXCEPTION 'count_unknown_codes returned %', unknown_total;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.products WHERE product_code LIKE 'KT-%' AND product_code <> 'KT-900'
  ) OR EXISTS (
    SELECT 1 FROM public.order_details WHERE product_code LIKE 'KT-%' AND product_code <> 'KT-900'
  ) OR EXISTS (
    SELECT 1 FROM public.shipment_details WHERE item_cd LIKE 'KT-%' AND item_cd <> 'KT-900'
  ) OR EXISTS (
    SELECT 1 FROM public.return_details WHERE product_code LIKE 'KT-%' AND product_code <> 'KT-900'
  ) OR EXISTS (
    SELECT 1 FROM public.inventory_records WHERE sku LIKE 'KT-%' AND sku <> 'KT-900'
  ) OR EXISTS (
    SELECT 1
    FROM public.kit_components AS k
    CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS u(part)
    WHERE u.part LIKE 'KT-%' AND u.part <> 'KT-900'
  ) THEN
    RAISE EXCEPTION 'a KT- product code was left outside the collision exception';
  END IF;

  IF (SELECT name FROM public.products WHERE product_code = 'KX-109') IS DISTINCT FROM name_109 THEN
    RAISE EXCEPTION 'KT-109 was not renamed to KX-109';
  END IF;
  IF EXISTS (SELECT 1 FROM public.products WHERE product_code = 'KT-109') THEN
    RAISE EXCEPTION 'KT-109 still exists';
  END IF;
  IF (SELECT name FROM public.products WHERE product_code = 'KX-900') IS DISTINCT FROM kx900_name
     OR (SELECT name FROM public.products WHERE product_code = 'KT-900') IS DISTINCT FROM kt900_name THEN
    RAISE EXCEPTION 'KT-900 or KX-900 changed';
  END IF;
  IF (SELECT count(*) FROM public.products WHERE product_code LIKE 'BKT-%') <> bkt_before
     OR (SELECT count(*) FROM public.products WHERE product_code LIKE 'SKT-%') <> skt_before
     OR (SELECT count(*) FROM public.products WHERE product_code IN (' KT-451', ' KT-512')) <> spaced_before
     OR (SELECT count(*) FROM public.products WHERE product_code IN ('kt-205', 'kt-287')) <> lower_before THEN
    RAISE EXCEPTION 'a product code that does not start with KT- was changed';
  END IF;
  IF (SELECT count(*) FILTER (WHERE location_code LIKE 'KT-%') FROM public.warehouse_locations) <> loc_kt_before
     OR (SELECT count(*) FILTER (WHERE location_code LIKE 'KX-%') FROM public.warehouse_locations) <> loc_kx_before THEN
    RAISE EXCEPTION 'warehouse location codes changed';
  END IF;
  IF EXISTS (SELECT 1 FROM public.products WHERE product_code LIKE 'BKX-%' OR product_code LIKE 'SKX-%') THEN
    RAISE EXCEPTION 'BKT- or SKT- was rewritten';
  END IF;
END $$;

COMMIT;
