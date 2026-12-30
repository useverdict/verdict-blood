-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_1
      JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
      WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
        AND rel_belongs_to_2."document_id" COLLATE "C" = $2::text
        AND rel_role_1."role" COLLATE "C" = 'admin'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
      WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
        AND rel_belongs_to_4."document_id" COLLATE "C" = $2::text
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
) AS allowed

-- op: filter_1 | params: 1
SELECT rel_belongs_to_2."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_belongs_to_2."document_id" IS NOT NULL
  AND rel_role_1."role" COLLATE "C" = 'admin'
UNION ALL
SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_3
JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
  AND rel_belongs_to_4."document_id" IS NOT NULL
  AND rel_role_3."role" COLLATE "C" = 'editor'

-- op: enumerate_2 | params: 1
SELECT rel_belongs_to_2."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_belongs_to_2."document_id" IS NOT NULL
  AND rel_role_1."role" COLLATE "C" = 'admin'
UNION ALL
SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_3
JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
  AND rel_belongs_to_4."document_id" IS NOT NULL
  AND rel_role_3."role" COLLATE "C" = 'editor'

-- op: sql_exists_3 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_1
      JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
      WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
        AND rel_belongs_to_2."document_id" COLLATE "C" = c.id
        AND rel_role_1."role" COLLATE "C" = 'admin'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
      WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
        AND rel_belongs_to_4."document_id" COLLATE "C" = c.id
        AND rel_role_3."role" COLLATE "C" = 'editor'
    ))
)

-- op: sql_enumerate_4 | params: 2
SELECT d.v0 FROM (
  SELECT rel_belongs_to_2."document_id" COLLATE "C" AS v0
  FROM "project_roles" AS rel_role_1
  JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
    AND rel_belongs_to_2."document_id" IS NOT NULL
    AND rel_role_1."role" COLLATE "C" = 'admin'
  UNION ALL
  SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
  FROM "project_roles" AS rel_role_3
  JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
  WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
    AND rel_belongs_to_4."document_id" IS NOT NULL
    AND rel_role_3."role" COLLATE "C" = 'editor'
) AS d WHERE d.v0 = ANY($2::text[])

-- op: query_5 | params: 1
SELECT rel_belongs_to_2."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE "C" = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_role_1."role" COLLATE "C" = 'admin'
  AND rel_belongs_to_2."document_id" IS NOT NULL
UNION
SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_3
JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_3."project_id"
WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
  AND rel_role_3."role" COLLATE "C" = 'editor'
  AND rel_belongs_to_4."document_id" IS NOT NULL
  AND NOT EXISTS (
  SELECT 1
  FROM "document_blocks" AS rel_blocked_5
  WHERE rel_blocked_5."document_id" COLLATE "C" = rel_belongs_to_4."document_id"
)

-- op: query_6 | params: 1
SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_role_1."role" COLLATE "C" = 'admin'
  AND rel_belongs_to_4."document_id" IS NOT NULL
UNION
SELECT rel_belongs_to_5."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_2
JOIN "project_documents" AS rel_belongs_to_5 ON rel_belongs_to_5."project_id" COLLATE "C" = rel_role_2."project_id"
WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
  AND rel_role_2."role" COLLATE "C" = 'admin'
  AND rel_belongs_to_5."document_id" IS NOT NULL
UNION
SELECT rel_belongs_to_6."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_3
JOIN "project_documents" AS rel_belongs_to_6 ON rel_belongs_to_6."project_id" COLLATE "C" = rel_role_3."project_id"
WHERE rel_role_3."actor_id" COLLATE "C" = $1::text
  AND rel_role_3."role" COLLATE "C" = 'editor'
  AND rel_belongs_to_6."document_id" IS NOT NULL

-- op: query_7 | params: 1
SELECT rel_belongs_to_3."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_1
JOIN "project_documents" AS rel_belongs_to_3 ON rel_belongs_to_3."project_id" COLLATE "C" = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE "C" = $1::text
  AND rel_role_1."role" COLLATE "C" = 'admin'
  AND rel_belongs_to_3."document_id" IS NOT NULL
UNION
SELECT rel_belongs_to_4."document_id" COLLATE "C" AS v0
FROM "project_roles" AS rel_role_2
JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE "C" = rel_role_2."project_id"
WHERE rel_role_2."actor_id" COLLATE "C" = $1::text
  AND rel_role_2."role" COLLATE "C" = 'editor''s'
  AND rel_belongs_to_4."document_id" IS NOT NULL

-- op: query_8 | params: 0
SELECT rel_assignment_1."project_id" COLLATE "C" AS v0
FROM "assignments" AS rel_assignment_1
WHERE rel_assignment_1."project_id" IS NOT NULL
  AND rel_assignment_1."role" COLLATE "C" = 'admin'
  AND rel_assignment_1."state" COLLATE "C" = 'active'
UNION
SELECT rel_assignment_2."project_id" COLLATE "C" AS v0
FROM "assignments" AS rel_assignment_2
WHERE rel_assignment_2."project_id" IS NOT NULL
  AND rel_assignment_2."role" COLLATE "C" = 'editor'
  AND rel_assignment_2."state" COLLATE "C" = 'pending'

-- op: query_9 | params: 1
SELECT rel_rank_1."project_id" COLLATE "C" AS v0
FROM "project_labels" AS rel_rank_1
WHERE rel_rank_1."project_id" IS NOT NULL
  AND rel_rank_1."actor_id" COLLATE "C" = $1::text
  AND rel_rank_1."label" COLLATE "C" = '1'
UNION
SELECT rel_rank_2."project_id" COLLATE "C" AS v0
FROM "project_levels" AS rel_rank_2
WHERE rel_rank_2."project_id" IS NOT NULL
  AND rel_rank_2."actor_id" COLLATE "C" = $1::text
  AND rel_rank_2."level" = '1'::bigint
