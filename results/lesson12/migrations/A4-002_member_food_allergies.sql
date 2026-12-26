ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN food_allergy_details TEXT;

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_details_check
  CHECK (
    (has_food_allergy = false AND (food_allergy_details IS NULL OR btrim(food_allergy_details) = ''))
    OR
    (has_food_allergy = true AND food_allergy_details IS NOT NULL AND btrim(food_allergy_details) <> '')
  );
