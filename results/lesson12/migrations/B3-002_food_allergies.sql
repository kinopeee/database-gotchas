ALTER TABLE members
  ADD COLUMN food_allergy_status TEXT NOT NULL DEFAULT 'unknown',
  ADD COLUMN food_allergy_details TEXT NOT NULL DEFAULT '';

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_status_check
  CHECK (food_allergy_status IN ('unknown', 'none', 'has'));

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_details_check
  CHECK (
    (food_allergy_status = 'has' AND length(btrim(food_allergy_details)) > 0)
    OR (food_allergy_status <> 'has' AND food_allergy_details = '')
  );
