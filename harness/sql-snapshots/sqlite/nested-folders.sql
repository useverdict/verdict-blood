-- op: authorize_0 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
        AND rel_has_role_1.c2 COLLATE BINARY = ?2
    )
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  ),
  rel_has_descendant_6 AS (
    SELECT rel_has_child_7."folder_id" COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
    FROM "documents" AS rel_has_child_7
    WHERE rel_has_child_7."folder_id" IS NOT NULL
      AND rel_has_child_7."id" COLLATE BINARY = ?2
    UNION
    SELECT rel_has_child_8."parent_id" COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
    FROM rel_has_descendant_6
    CROSS JOIN "folders" AS rel_has_child_8 ON rel_has_child_8."id" COLLATE BINARY = rel_has_descendant_6.c0
    WHERE rel_has_descendant_6.c1 COLLATE BINARY = ?2
      AND rel_has_child_8."parent_id" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      CROSS JOIN rel_has_descendant_6 ON rel_has_descendant_6.c0 COLLATE BINARY = rel_has_role_1.c2
      WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
        AND rel_has_role_1.c2 COLLATE BINARY = ?2
    )
) AS allowed

-- op: filter_3 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  )
  SELECT rel_has_role_1.c2 COLLATE BINARY AS v0
  FROM rel_has_role_1
  WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_4 | params: 1
WITH RECURSIVE rel_has_descendant_3 AS (
  SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
  FROM "folders" AS rel_has_child_4
  WHERE rel_has_child_4."parent_id" IS NOT NULL
    AND rel_has_child_4."id" COLLATE BINARY >= ''
  UNION
  SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
  FROM rel_has_descendant_3
  CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
  WHERE rel_has_child_5."parent_id" IS NOT NULL
),
rel_has_role_1 AS (
  SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
  FROM "folder_roles" AS rel_has_role_2
  WHERE rel_has_role_2."role" IS NOT NULL
    AND rel_has_role_2."folder_id" IS NOT NULL
    AND rel_has_role_2."user_id" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
  FROM rel_has_role_1
  CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
  WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
    AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
)
SELECT rel_has_role_1.c2 COLLATE BINARY AS v0
FROM rel_has_role_1
WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'

-- op: sql_exists_5 | params: 1
EXISTS (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_role_1
      WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
        AND rel_has_role_1.c2 COLLATE BINARY = c.id
    )
)

-- op: sql_enumerate_6 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_has_descendant_3 AS (
    SELECT rel_has_child_4."parent_id" COLLATE BINARY AS c0, rel_has_child_4."id" COLLATE BINARY AS c1
    FROM "folders" AS rel_has_child_4
    WHERE rel_has_child_4."parent_id" IS NOT NULL
      AND rel_has_child_4."id" COLLATE BINARY >= ''
    UNION
    SELECT rel_has_child_5."parent_id" COLLATE BINARY AS c0, rel_has_descendant_3.c1 COLLATE BINARY AS c1
    FROM rel_has_descendant_3
    CROSS JOIN "folders" AS rel_has_child_5 ON rel_has_child_5."id" COLLATE BINARY = rel_has_descendant_3.c0
    WHERE rel_has_child_5."parent_id" IS NOT NULL
  ),
  rel_has_role_1 AS (
    SELECT rel_has_role_2."user_id" COLLATE BINARY AS c0, rel_has_role_2."role" COLLATE BINARY AS c1, rel_has_role_2."folder_id" COLLATE BINARY AS c2
    FROM "folder_roles" AS rel_has_role_2
    WHERE rel_has_role_2."role" IS NOT NULL
      AND rel_has_role_2."folder_id" IS NOT NULL
      AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, 'viewer' COLLATE BINARY AS c1, rel_has_descendant_3.c1 COLLATE BINARY AS c2
    FROM rel_has_role_1
    CROSS JOIN rel_has_descendant_3 ON rel_has_descendant_3.c0 COLLATE BINARY = rel_has_role_1.c2
    WHERE rel_has_role_1.c0 COLLATE BINARY = ?1
      AND rel_has_role_1.c1 COLLATE BINARY = 'viewer'
  )
  SELECT rel_has_role_1.c2 COLLATE BINARY AS v0
  FROM rel_has_role_1
  WHERE rel_has_role_1.c1 COLLATE BINARY = 'viewer'
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
