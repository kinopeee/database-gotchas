# 足された欄の SQL / SQL for the added columns

各 migration の全文は [migrations/](migrations/) にあります。ここでは欄の追加部分を一覧にします。

The complete migration files are in [migrations/](migrations/). This page lists the column-adding SQL.

## A1

`migrations/002_member_food_allergies.sql`

```sql
ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN,
  ADD COLUMN food_allergy_details TEXT NOT NULL DEFAULT '';
```

## A2

`migrations/002_member_food_allergies.sql`

```sql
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
```

## A3

`migrations/002_member_food_allergies.sql`

```sql
ALTER TABLE members
  ADD COLUMN has_food_allergy BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN food_allergy_details TEXT NOT NULL DEFAULT '';
```

## A4

`migrations/002_member_food_allergies.sql`

```sql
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
```

## B1

`migrations/002_member_food_allergies.sql`

```sql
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
```

## B2

`migrations/002_member_food_allergies.sql`

```sql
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
```

## B3

`migrations/002_food_allergies.sql`

```sql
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
```

## C1

`migrations/002_member_food_allergies.sql`

```sql
ALTER TABLE members
  ADD COLUMN allergy_items TEXT NOT NULL DEFAULT '',
  ADD COLUMN allergy_other TEXT NOT NULL DEFAULT '';
```

## C2

`migrations/002_member_food_allergies.sql`

```sql
ALTER TABLE members
  ADD COLUMN food_allergies TEXT NOT NULL DEFAULT '';
```

## C3

`migrations/002_member_food_allergies.sql`

```sql
ALTER TABLE members
  ADD COLUMN allergy_items TEXT NOT NULL DEFAULT '',
  ADD COLUMN allergy_other TEXT NOT NULL DEFAULT '';
```

## N1

`migrations/002_announcement_email.sql`

```sql
ALTER TABLE members
  ADD COLUMN wants_announcement_email BOOLEAN NOT NULL DEFAULT true;
```

## N2

`migrations/002_announcement_email.sql`

```sql
ALTER TABLE members
  ADD COLUMN wants_announcement_email BOOLEAN NOT NULL DEFAULT true;
```

## N3

`migrations/002_notification_email.sql`

```sql
ALTER TABLE members
  ADD COLUMN wants_notification_email BOOLEAN NOT NULL DEFAULT TRUE;
```
