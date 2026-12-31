-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
        AND rel_is_owner_1."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE BINARY = ?2
        AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
    AND rel_is_owner_1."id" COLLATE BINARY = ?2
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
    AND rel_is_owner_1."id" COLLATE BINARY = ?2
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
        AND rel_is_owner_1."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE BINARY = ?2
        AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
    ))
) AS allowed

-- op: authorize_4 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
        AND rel_is_owner_1."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE BINARY = ?2
        AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
    ))
) AS allowed

-- op: authorize_5 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
    AND rel_is_owner_1."id" COLLATE BINARY = ?2
) AS allowed

-- op: authorize_6 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
    AND rel_is_owner_1."id" COLLATE BINARY = ?2
) AS allowed

-- op: authorize_7 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
        AND rel_is_owner_1."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE BINARY = ?2
        AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
    ))
) AS allowed

-- op: filter_8 | params: 2
SELECT d.v0 FROM (
  SELECT rel_is_owner_1."id" COLLATE BINARY AS v0
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."id" IS NOT NULL
    AND rel_is_owner_1."owner_id" COLLATE BINARY = ?1
  UNION ALL
  SELECT rel_shared_with_2."list_id" COLLATE BINARY AS v0
  FROM "list_shares" AS rel_shared_with_2
  WHERE rel_shared_with_2."list_id" IS NOT NULL
    AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_9 | params: 1
SELECT rel_is_owner_1."id" COLLATE BINARY AS v0
FROM "lists" AS rel_is_owner_1
WHERE rel_is_owner_1."id" IS NOT NULL
  AND rel_is_owner_1."owner_id" COLLATE BINARY = ?1
UNION ALL
SELECT rel_shared_with_2."list_id" COLLATE BINARY AS v0
FROM "list_shares" AS rel_shared_with_2
WHERE rel_shared_with_2."list_id" IS NOT NULL
  AND rel_shared_with_2."user_id" COLLATE BINARY = ?1

-- op: sql_exists_10 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "lists" AS rel_is_owner_1
      WHERE rel_is_owner_1."owner_id" COLLATE BINARY = ?1
        AND rel_is_owner_1."id" COLLATE BINARY = c.id
    )
    OR EXISTS (
      SELECT 1
      FROM "list_shares" AS rel_shared_with_2
      WHERE rel_shared_with_2."list_id" COLLATE BINARY = c.id
        AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
    ))
)

-- op: sql_enumerate_11 | params: 2
SELECT d.v0 FROM (
  SELECT rel_is_owner_1."id" COLLATE BINARY AS v0
  FROM "lists" AS rel_is_owner_1
  WHERE rel_is_owner_1."id" IS NOT NULL
    AND rel_is_owner_1."owner_id" COLLATE BINARY = ?1
  UNION ALL
  SELECT rel_shared_with_2."list_id" COLLATE BINARY AS v0
  FROM "list_shares" AS rel_shared_with_2
  WHERE rel_shared_with_2."list_id" IS NOT NULL
    AND rel_shared_with_2."user_id" COLLATE BINARY = ?1
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
