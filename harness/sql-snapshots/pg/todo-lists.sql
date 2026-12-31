-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
        AND rel_is_owner_1."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE "C" = $2::text
        AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
    AND rel_is_owner_1."id" COLLATE "C" = $2::text
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
    AND rel_is_owner_1."id" COLLATE "C" = $2::text
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
        AND rel_is_owner_1."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE "C" = $2::text
        AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
    ))
) AS allowed

-- op: authorize_4 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
        AND rel_is_owner_1."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE "C" = $2::text
        AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
    ))
) AS allowed

-- op: authorize_5 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
    AND rel_is_owner_1."id" COLLATE "C" = $2::text
) AS allowed

-- op: authorize_6 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
    AND rel_is_owner_1."id" COLLATE "C" = $2::text
) AS allowed

-- op: authorize_7 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
        AND rel_is_owner_1."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE "C" = $2::text
        AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
    ))
) AS allowed

-- op: filter_8 | params: 1
SELECT rel_is_owner_1."id" COLLATE "C" AS v0
FROM "lists" AS rel_is_owner_1
WHERE rel_is_owner_1."id" IS NOT NULL
  AND rel_is_owner_1."owner_id" COLLATE "C" = $1::text
UNION ALL
SELECT rel_shared_with_2."list_id" COLLATE "C" AS v0
FROM "list_shares" AS rel_shared_with_2
WHERE rel_shared_with_2."list_id" IS NOT NULL
  AND rel_shared_with_2."user_id" COLLATE "C" = $1::text

-- op: enumerate_9 | params: 1
SELECT rel_is_owner_1."id" COLLATE "C" AS v0
FROM "lists" AS rel_is_owner_1
WHERE rel_is_owner_1."id" IS NOT NULL
  AND rel_is_owner_1."owner_id" COLLATE "C" = $1::text
UNION ALL
SELECT rel_shared_with_2."list_id" COLLATE "C" AS v0
FROM "list_shares" AS rel_shared_with_2
WHERE rel_shared_with_2."list_id" IS NOT NULL
  AND rel_shared_with_2."user_id" COLLATE "C" = $1::text

-- op: sql_exists_10 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE "C" = $1::text
        AND rel_is_owner_1."id" COLLATE "C" = c.id
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE "C" = c.id
        AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
    ))
)

-- op: sql_enumerate_11 | params: 2
SELECT d.v0 FROM (
  SELECT rel_is_owner_1."id" COLLATE "C" AS v0
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."id" IS NOT NULL
    AND rel_is_owner_1."owner_id" COLLATE "C" = $1::text
  UNION ALL
  SELECT rel_shared_with_2."list_id" COLLATE "C" AS v0
  FROM "list_shares" AS rel_shared_with_2
  WHERE rel_shared_with_2."list_id" IS NOT NULL
    AND rel_shared_with_2."user_id" COLLATE "C" = $1::text
) AS d WHERE d.v0 = ANY($2::text[])
