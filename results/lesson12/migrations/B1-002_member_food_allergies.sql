ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN,
  ADD COLUMN food_allergy_details TEXT;

ALTER TABLE members
  ADD CONSTRAINT members_food_allergy_details_check
  CHECK (
    has_food_allergy IS TRUE
    OR food_allergy_details IS NULL
    OR btrim(food_allergy_details) = ''
  );
