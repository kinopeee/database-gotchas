ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN,
  ADD COLUMN food_allergy_details TEXT;

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_details_check
  CHECK (
    CASE
      WHEN has_food_allergy IS TRUE THEN
        food_allergy_details IS NOT NULL AND length(btrim(food_allergy_details)) > 0
      ELSE
        food_allergy_details IS NULL OR length(btrim(food_allergy_details)) = 0
    END
  );
