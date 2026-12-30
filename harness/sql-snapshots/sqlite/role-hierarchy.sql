-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'editor'
        AND rel_in_workspace_3."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY = 'admin'
        AND rel_in_workspace_4."id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'admin'
        AND rel_in_workspace_2."id" COLLATE BINARY = ?2
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'viewer'
        AND rel_in_workspace_4."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_5 ON rel_in_workspace_5."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY = 'editor'
        AND rel_in_workspace_5."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_3
      JOIN "documents" AS rel_in_workspace_6 ON rel_in_workspace_6."workspace_id" COLLATE BINARY = rel_has_role_3."workspace_id"
      WHERE rel_has_role_3."user_id" COLLATE BINARY = ?1
        AND rel_has_role_3."role" COLLATE BINARY = 'admin'
        AND rel_in_workspace_6."id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'editor'
        AND rel_in_workspace_3."id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY = 'admin'
        AND rel_in_workspace_4."id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: filter_4 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_3."id" COLLATE BINARY AS v0
  FROM "workspace_roles" AS rel_has_role_1
  CROSS JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
  WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
    AND rel_has_role_1."role" COLLATE BINARY = 'editor'
    AND rel_in_workspace_3."id" IS NOT NULL
  UNION ALL
  SELECT rel_in_workspace_4."id" COLLATE BINARY AS v0
  FROM "workspace_roles" AS rel_has_role_2
  CROSS JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
  WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
    AND rel_has_role_2."role" COLLATE BINARY = 'admin'
    AND rel_in_workspace_4."id" IS NOT NULL
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_5 | params: 1
SELECT rel_in_workspace_3."id" COLLATE BINARY AS v0
FROM "workspace_roles" AS rel_has_role_1
CROSS JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
  AND rel_has_role_1."role" COLLATE BINARY = 'editor'
  AND rel_in_workspace_3."id" IS NOT NULL
UNION ALL
SELECT rel_in_workspace_4."id" COLLATE BINARY AS v0
FROM "workspace_roles" AS rel_has_role_2
CROSS JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
  AND rel_has_role_2."role" COLLATE BINARY = 'admin'
  AND rel_in_workspace_4."id" IS NOT NULL

-- op: sql_exists_6 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'editor'
        AND rel_in_workspace_3."id" COLLATE BINARY = c.id
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY = 'admin'
        AND rel_in_workspace_4."id" COLLATE BINARY = c.id
    ))
)

-- op: sql_enumerate_7 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_3."id" COLLATE BINARY AS v0
  FROM "workspace_roles" AS rel_has_role_1
  CROSS JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE BINARY = rel_has_role_1."workspace_id"
  WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
    AND rel_has_role_1."role" COLLATE BINARY = 'editor'
    AND rel_in_workspace_3."id" IS NOT NULL
  UNION ALL
  SELECT rel_in_workspace_4."id" COLLATE BINARY AS v0
  FROM "workspace_roles" AS rel_has_role_2
  CROSS JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE BINARY = rel_has_role_2."workspace_id"
  WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
    AND rel_has_role_2."role" COLLATE BINARY = 'admin'
    AND rel_in_workspace_4."id" IS NOT NULL
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
