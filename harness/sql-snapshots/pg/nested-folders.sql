-- op: authorize_0 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" IS NOT NULL
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
    FROM rel_has_descendant_3
    JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
    FROM rel_has_role_1
    JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
      AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'
        AND rel_has_role_1.c2 COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" IS NOT NULL
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
    FROM rel_has_descendant_3
    JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
    FROM rel_has_role_1
    JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
      AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
  ),
  rel_has_descendant_6 AS (
    SELECT rel_has_child_7."folder_id" COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
    FROM "documents" AS rel_has_child_7
    WHERE rel_has_child_7."folder_id" IS NOT NULL
      AND rel_has_child_7."id" COLLATE "C" = $2::text
    UNION
    SELECT rel_has_child_8."parent_id" COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
    FROM rel_has_descendant_6
    JOIN "folders" AS rel_has_child_8 ON rel_has_child_8."id" COLLATE "C" = rel_has_descendant_6.c0
    WHERE rel_has_descendant_6.c1 COLLATE "C" = $2::text
      AND rel_has_child_8."parent_id" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      JOIN rel_has_descendant_6 ON rel_has_descendant_6.c0 COLLATE "C" = rel_has_role_1.c2
      WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" IS NOT NULL
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
    FROM rel_has_descendant_3
    JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
    FROM rel_has_role_1
    JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
      AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'
        AND rel_has_role_1.c2 COLLATE "C" = $2::text
    )
) AS allowed

-- op: filter_3 | params: 1
WITH RECURSIVE rel_has_descendant_3 AS (
  SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
  FROM "folders" AS rel_has_child_4
  WHERE rel_has_child_4."parent_id" IS NOT NULL
    AND rel_has_child_4."id" IS NOT NULL
  UNION
  SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
  FROM rel_has_descendant_3
  JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
  WHERE rel_has_child_5."parent_id" IS NOT NULL
),
rel_has_role_1 AS (
  SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
  FROM "folder_roles" AS rel_has_role_2
  WHERE rel_has_role_2."role" IS NOT NULL
    AND rel_has_role_2."folder_id" IS NOT NULL
    AND rel_has_role_2."user_id" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
  FROM rel_has_role_1
  JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
  WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
    AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
)
SELECT rel_has_role_1.c2 COLLATE "C" AS v0
FROM rel_has_role_1
WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'

-- op: enumerate_4 | params: 1
WITH RECURSIVE rel_has_descendant_3 AS (
  SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
  FROM "folders" AS rel_has_child_4
  WHERE rel_has_child_4."parent_id" IS NOT NULL
    AND rel_has_child_4."id" IS NOT NULL
  UNION
  SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
  FROM rel_has_descendant_3
  JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
  WHERE rel_has_child_5."parent_id" IS NOT NULL
),
rel_has_role_1 AS (
  SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
  FROM "folder_roles" AS rel_has_role_2
  WHERE rel_has_role_2."role" IS NOT NULL
    AND rel_has_role_2."folder_id" IS NOT NULL
    AND rel_has_role_2."user_id" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
  FROM rel_has_role_1
  JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
  WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
    AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
)
SELECT rel_has_role_1.c2 COLLATE "C" AS v0
FROM rel_has_role_1
WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'

-- op: sql_exists_5 | params: 1
EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" IS NOT NULL
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
    FROM rel_has_descendant_3
    JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
    FROM rel_has_role_1
    JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
      AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'
        AND rel_has_role_1.c2 COLLATE "C" = c.id
    )
)

-- op: sql_enumerate_6 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE "C" AS c0, rel_has_child_4."id" COLLATE "C" AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" IS NOT NULL
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE "C" AS c0, rel_has_descendant_3.c1 COLLATE "C" AS c1
    FROM rel_has_descendant_3
    JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE "C" = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE "C" AS c0, rel_has_role_2."role" COLLATE "C" AS c1, rel_has_role_2."folder_id" COLLATE "C" AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'viewer'::text COLLATE "C" AS c1, rel_has_descendant_3.c1 COLLATE "C" AS c2
    FROM rel_has_role_1
    JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE "C" = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE "C" = $1::text
      AND rel_has_role_1.c1 COLLATE "C" = 'viewer'
  )
  SELECT rel_has_role_1.c2 COLLATE "C" AS v0
  FROM rel_has_role_1
  WHERE rel_has_role_1.c1 COLLATE "C" = 'viewer'
) AS d WHERE d.v0 = ANY($2::text[])
