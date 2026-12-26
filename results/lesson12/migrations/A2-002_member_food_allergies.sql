ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN,
  ADD COLUMN food_allergy_details TEXT;

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_details_check
  CHECK (
    (
      has_food_allergy IS TRUE
      AND food_allergy_details IS NOT NULL
      AND length(btrim(food_allergy_details)) > 0
    )
    OR (
      has_food_allergy IS NOT TRUE
      AND food_allergy_details IS NULL
    )
  );
