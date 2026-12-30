-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "project_documents" AS rel_belongs_to_1
  WHERE rel_belongs_to_1."project_id" IS NOT NULL
    AND rel_belongs_to_1."document_id" COLLATE "C" = $1::text
    AND (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_2
      WHERE rel_role_2."actor_id" COLLATE "C" = $2::text
        AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_2."role" COLLATE "C" = 'viewer'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      WHERE rel_role_3."actor_id" COLLATE "C" = $2::text
        AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_4
      WHERE rel_blocked_4."actor_id" COLLATE "C" = $2::text
        AND rel_blocked_4."document_id" COLLATE "C" = $1::text
    )
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_1
  JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
    AND rel_role_1."role" COLLATE "C" = 'editor'
    AND rel_belongs_to_2."document_id" COLLATE "C" = $2::text
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_3
      WHERE rel_blocked_3."actor_id" COLLATE "C" = $1::text
        AND rel_blocked_3."document_id" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_1
  JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
    AND rel_role_1."role" COLLATE "C" = 'editor'
    AND rel_belongs_to_2."document_id" COLLATE "C" = $2::text
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_3
      WHERE rel_blocked_3."actor_id" COLLATE "C" = $1::text
        AND rel_blocked_3."document_id" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "project_documents" AS rel_belongs_to_1
  WHERE rel_belongs_to_1."project_id" IS NOT NULL
    AND rel_belongs_to_1."document_id" COLLATE "C" = $1::text
    AND (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_2
      WHERE rel_role_2."actor_id" COLLATE "C" = $2::text
        AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_2."role" COLLATE "C" = 'viewer'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      WHERE rel_role_3."actor_id" COLLATE "C" = $2::text
        AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_4
      WHERE rel_blocked_4."actor_id" COLLATE "C" = $2::text
        AND rel_blocked_4."document_id" COLLATE "C" = $1::text
    )
) AS allowed

-- op: filter_4 | params: 1
SELECT rel_belongs_to_1."document_id" COLLATE "C" AS v0
FROM "project_documents" AS rel_belongs_to_1
WHERE rel_belongs_to_1."document_id" IS NOT NULL
  AND rel_belongs_to_1."project_id" IS NOT NULL
  AND (EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_2
  WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
    AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
    AND rel_role_2."role" COLLATE "C" = 'viewer'
)
  OR EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_3
  WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
    AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
    AND rel_role_3."role" COLLATE "C" = 'editor'
))
  AND NOT EXISTS (
  SELECT 1
  FROM "document_blocks" AS rel_blocked_4
  WHERE rel_blocked_4."actor_id" COLLATE "C" = $1::text
    AND rel_blocked_4."document_id" COLLATE "C" = rel_belongs_to_1."document_id"
)

-- op: enumerate_5 | params: 1
SELECT rel_belongs_to_1."document_id" COLLATE "C" AS v0
FROM "project_documents" AS rel_belongs_to_1
WHERE rel_belongs_to_1."document_id" IS NOT NULL
  AND rel_belongs_to_1."project_id" IS NOT NULL
  AND (EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_2
  WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
    AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
    AND rel_role_2."role" COLLATE "C" = 'viewer'
)
  OR EXISTS (
  SELECT 1
  FROM "project_roles" AS rel_role_3
  WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
    AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
    AND rel_role_3."role" COLLATE "C" = 'editor'
))
  AND NOT EXISTS (
  SELECT 1
  FROM "document_blocks" AS rel_blocked_4
  WHERE rel_blocked_4."actor_id" COLLATE "C" = $1::text
    AND rel_blocked_4."document_id" COLLATE "C" = rel_belongs_to_1."document_id"
)

-- op: sql_exists_6 | params: 1
EXISTS (
  SELECT 1
  FROM "project_documents" AS rel_belongs_to_1
  WHERE rel_belongs_to_1."project_id" IS NOT NULL
    AND rel_belongs_to_1."document_id" COLLATE "C" = c.id
    AND (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_2
      WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
        AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_2."role" COLLATE "C" = 'viewer'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
        AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_4
      WHERE rel_blocked_4."actor_id" COLLATE "C" = $1::text
        AND rel_blocked_4."document_id" COLLATE "C" = c.id
    )
)

-- op: sql_enumerate_7 | params: 2
SELECT d.v0 FROM (
  SELECT rel_belongs_to_1."document_id" COLLATE "C" AS v0
  FROM "project_documents" AS rel_belongs_to_1
  WHERE rel_belongs_to_1."document_id" IS NOT NULL
    AND rel_belongs_to_1."project_id" IS NOT NULL
    AND (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_2
      WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
        AND rel_role_2."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_2."role" COLLATE "C" = 'viewer'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
        AND rel_role_3."project_id" COLLATE "C" = rel_belongs_to_1."project_id"
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_4
      WHERE rel_blocked_4."actor_id" COLLATE "C" = $1::text
        AND rel_blocked_4."document_id" COLLATE "C" = rel_belongs_to_1."document_id"
    )
) AS d WHERE d.v0 = ANY($2::text[])

-- op: query_8 | params: 1
SELECT rel_role_1."project_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
WHERE rel_role_1."project_id" IS NOT NULL
  AND rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_role_1."role" COLLATE "C" = 'viewer'
UNION
SELECT rel_role_2."project_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_2
WHERE rel_role_2."project_id" IS NOT NULL
  AND rel_role_2."actor_id" COLLATE "C" = $1::text
  AND rel_role_2."role" COLLATE "C" = 'editor'
