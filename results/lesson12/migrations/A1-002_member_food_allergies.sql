ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN,
  ADD COLUMN food_allergy_details TEXT NOT NULL DEFAULT '';
