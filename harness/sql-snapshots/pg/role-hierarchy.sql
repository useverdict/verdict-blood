-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
        AND rel_has_role_1."role" COLLATE "C" = 'editor'
        AND rel_in_workspace_3."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
        AND rel_has_role_2."role" COLLATE "C" = 'admin'
        AND rel_in_workspace_4."id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
        AND rel_has_role_1."role" COLLATE "C" = 'admin'
        AND rel_in_workspace_2."id" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
        AND rel_has_role_1."role" COLLATE "C" = 'viewer'
        AND rel_in_workspace_4."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_5 ON rel_in_workspace_5."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
        AND rel_has_role_2."role" COLLATE "C" = 'editor'
        AND rel_in_workspace_5."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_3
      JOIN "documents" AS rel_in_workspace_6 ON rel_in_workspace_6."workspace_id" COLLATE "C" = rel_has_role_3."workspace_id"
      WHERE rel_has_role_3."user_id" COLLATE "C" = $1::text
        AND rel_has_role_3."role" COLLATE "C" = 'admin'
        AND rel_in_workspace_6."id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
        AND rel_has_role_1."role" COLLATE "C" = 'editor'
        AND rel_in_workspace_3."id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
        AND rel_has_role_2."role" COLLATE "C" = 'admin'
        AND rel_in_workspace_4."id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: filter_4 | params: 1
SELECT rel_in_workspace_3."id" COLLATE "C" AS v0
FROM "workspace_roles" AS rel_has_role_1
JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
  AND rel_has_role_1."role" COLLATE "C" = 'editor'
  AND rel_in_workspace_3."id" IS NOT NULL
UNION ALL
SELECT rel_in_workspace_4."id" COLLATE "C" AS v0
FROM "workspace_roles" AS rel_has_role_2
JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
  AND rel_has_role_2."role" COLLATE "C" = 'admin'
  AND rel_in_workspace_4."id" IS NOT NULL

-- op: enumerate_5 | params: 1
SELECT rel_in_workspace_3."id" COLLATE "C" AS v0
FROM "workspace_roles" AS rel_has_role_1
JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
  AND rel_has_role_1."role" COLLATE "C" = 'editor'
  AND rel_in_workspace_3."id" IS NOT NULL
UNION ALL
SELECT rel_in_workspace_4."id" COLLATE "C" AS v0
FROM "workspace_roles" AS rel_has_role_2
JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
  AND rel_has_role_2."role" COLLATE "C" = 'admin'
  AND rel_in_workspace_4."id" IS NOT NULL

-- op: sql_exists_6 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_1
      JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
      WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
        AND rel_has_role_1."role" COLLATE "C" = 'editor'
        AND rel_in_workspace_3."id" COLLATE "C" = c.id
    )
    OR EXISTS (
      SELECT 1
      FROM "workspace_roles" AS rel_has_role_2
      JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
      WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
        AND rel_has_role_2."role" COLLATE "C" = 'admin'
        AND rel_in_workspace_4."id" COLLATE "C" = c.id
    ))
)

-- op: sql_enumerate_7 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_3."id" COLLATE "C" AS v0
  FROM "workspace_roles" AS rel_has_role_1
  JOIN "documents" AS rel_in_workspace_3 ON rel_in_workspace_3."workspace_id" COLLATE "C" = rel_has_role_1."workspace_id"
  WHERE rel_has_role_1."user_id" COLLATE "C" = $1::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_in_workspace_3."id" IS NOT NULL
  UNION ALL
  SELECT rel_in_workspace_4."id" COLLATE "C" AS v0
  FROM "workspace_roles" AS rel_has_role_2
  JOIN "documents" AS rel_in_workspace_4 ON rel_in_workspace_4."workspace_id" COLLATE "C" = rel_has_role_2."workspace_id"
  WHERE rel_has_role_2."user_id" COLLATE "C" = $1::text
    AND rel_has_role_2."role" COLLATE "C" = 'admin'
    AND rel_in_workspace_4."id" IS NOT NULL
) AS d WHERE d.v0 = ANY($2::text[])
