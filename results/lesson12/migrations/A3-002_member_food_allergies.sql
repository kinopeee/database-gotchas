ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN food_allergy_details TEXT NOT NULL DEFAULT '';
