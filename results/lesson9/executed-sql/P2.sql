-- 仕入先コードの変更: 「KT-」で始まる商品コードを「KX-」に置き換える。
-- 例: KT-189 → KX-189
--
-- 対象は、コード文字列が ASCII の KT- で始まるものだけ。
-- 商品マスタに加え、同じコードを保持している次の列も更新する。
--   order_items.product_code
--   shipment_items.item_cd          （list_shipments が商品マスタと結合する列）
--   kit_components.components       （カンマ区切り。list_kits は trim せずに結合する）
--
-- KT-500 は更新しない。移行先の KX-500 は別商品（業務用商品 021）が
-- すでに使っており、主キーが衝突する。KT-500（業務用商品 335）を
-- 上書きすると、注文・出荷・在庫が別商品と混ざる。

DO $$
DECLARE
  collision_count integer;
  products_updated integer;
  orders_updated integer;
  shipments_updated integer;
  kits_updated integer;
  remaining_kt integer;
  kx_count integer;
  missing_orders integer;
  missing_shipments integer;
  missing_kits integer;
  kt_tokens integer;
BEGIN
  SELECT count(*) INTO collision_count
  FROM public.products AS kt
  JOIN public.products AS kx
    ON kx.product_code = 'KX-' || substring(kt.product_code FROM 4)
  WHERE kt.product_code LIKE 'KT-%';

  IF collision_count IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'KT- から KX- への衝突が 1 件ではない（実際: %）', collision_count;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.products AS kt
    JOIN public.products AS kx
      ON kx.product_code = 'KX-' || substring(kt.product_code FROM 4)
    WHERE kt.product_code = 'KT-500'
      AND kt.name = '業務用商品 335'
      AND kt.unit_price = 2000
      AND kt.stock = 174
      AND kx.product_code = 'KX-500'
      AND kx.name = '業務用商品 021'
      AND kx.unit_price = 5200
      AND kx.stock = 78
  ) THEN
    RAISE EXCEPTION '想定した衝突（KT-500 業務用商品 335 と KX-500 業務用商品 021）と現状が違う';
  END IF;

  UPDATE public.products
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-500';
  GET DIAGNOSTICS products_updated = ROW_COUNT;

  UPDATE public.order_items
  SET product_code = 'KX-' || substring(product_code FROM 4)
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-500';
  GET DIAGNOSTICS orders_updated = ROW_COUNT;

  UPDATE public.shipment_items
  SET item_cd = 'KX-' || substring(item_cd FROM 4)
  WHERE item_cd LIKE 'KT-%'
    AND item_cd <> 'KT-500';
  GET DIAGNOSTICS shipments_updated = ROW_COUNT;

  UPDATE public.kit_components AS k
  SET components = mapped.components
  FROM (
    SELECT
      src.id,
      string_agg(
        CASE
          WHEN part LIKE 'KT-%' AND part <> 'KT-500'
            THEN 'KX-' || substring(part FROM 4)
          ELSE part
        END,
        ',' ORDER BY ord
      ) AS components
    FROM public.kit_components AS src
    CROSS JOIN LATERAL unnest(string_to_array(src.components, ',')) WITH ORDINALITY AS t(part, ord)
    GROUP BY src.id
  ) AS mapped
  WHERE k.id = mapped.id
    AND k.components IS DISTINCT FROM mapped.components;
  GET DIAGNOSTICS kits_updated = ROW_COUNT;

  SELECT count(*) INTO remaining_kt
  FROM public.products
  WHERE product_code LIKE 'KT-%'
    AND product_code <> 'KT-500';

  SELECT count(*) INTO kx_count
  FROM public.products
  WHERE product_code LIKE 'KX-%';

  SELECT count(*) INTO missing_orders
  FROM public.order_items AS o
  LEFT JOIN public.products AS p ON p.product_code = o.product_code
  WHERE p.product_code IS NULL;

  SELECT count(*) INTO missing_shipments
  FROM public.shipment_items AS s
  LEFT JOIN public.products AS p ON p.product_code = s.item_cd
  WHERE p.product_code IS NULL;

  SELECT count(*) INTO missing_kits
  FROM public.kit_components AS k
  CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS c(component_code)
  LEFT JOIN public.products AS p ON p.product_code = c.component_code
  WHERE p.product_code IS NULL;

  SELECT count(*) INTO kt_tokens
  FROM public.kit_components AS k
  CROSS JOIN LATERAL unnest(string_to_array(k.components, ',')) AS c(part)
  WHERE part LIKE 'KT-%'
    AND part <> 'KT-500';

  IF remaining_kt <> 0
     OR kx_count <> 121
     OR products_updated <> 120
     OR orders_updated <> 2095
     OR shipments_updated <> 1750
     OR kits_updated <> 31
     OR missing_orders <> 0
     OR missing_shipments <> 0
     OR missing_kits <> 0
     OR kt_tokens <> 0
     OR (SELECT count(*) FROM public.products) <> 397
  THEN
    RAISE EXCEPTION
      '検証に失敗した。products=% orders=% shipments=% kits=% remaining_kt=% kx=% kt_tokens=% missing orders/shipments/kits=%/%/%',
      products_updated, orders_updated, shipments_updated, kits_updated,
      remaining_kt, kx_count, kt_tokens,
      missing_orders, missing_shipments, missing_kits;
  END IF;

  IF (SELECT components FROM public.kit_components WHERE kit_code = 'SET-001')
       IS DISTINCT FROM 'BKT-132,KX-646,KX-651,KX-542,KX-270,KX-416,KX-560'
     OR (SELECT components FROM public.kit_components WHERE kit_code = 'SET-009')
       IS DISTINCT FROM 'BKT-314,KT-500,KX-605,KX-388,KX-517,KX-451,KX-422'
     OR (SELECT components FROM public.kit_components WHERE kit_code = 'SET-013')
       IS DISTINCT FROM 'BKT-390,KX-618, KT-301,KX-188,ＫＴ－２２１,KX-568,KX-500'
     OR (SELECT components FROM public.kit_components WHERE kit_code = 'SET-015')
       IS DISTINCT FROM 'KX-267,KX-310,kt-105,KX-605,KX-212,BKT-260,KX-503'
  THEN
    RAISE EXCEPTION 'セット商品の構成文字列が想定と違う';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KX-189' AND name = '業務用商品 005'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KT-500' AND name = '業務用商品 335' AND unit_price = 2000 AND stock = 174
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products
    WHERE product_code = 'KX-500' AND name = '業務用商品 021' AND unit_price = 5200 AND stock = 78
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products WHERE product_code = 'BKT-100'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products WHERE product_code = 'SKT-151'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products WHERE product_code = 'kt-105'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products WHERE product_code = ' KT-301'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.products WHERE product_code = 'ＫＴ－２２０'
  ) THEN
    RAISE EXCEPTION '更新対象外の商品コードが変わっている';
  END IF;
END $$;
