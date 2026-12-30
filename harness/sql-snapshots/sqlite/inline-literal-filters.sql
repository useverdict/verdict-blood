-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_1
      JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
      WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
        AND rel_belongs_to_2."document_id" COLLATE BINARY = ?2
        AND rel_role_1."role" COLLATE BINARY = 'admin'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
      WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
        AND rel_belongs_to_4."document_id" COLLATE BINARY = ?2
        AND rel_role_3."role" COLLATE BINARY = 'editor'
    ))
) AS allowed

-- op: filter_1 | params: 2
SELECT d.v0 FROM (
  SELECT rel_belongs_to_2."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_1
  CROSS JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
    AND rel_belongs_to_2."document_id" IS NOT NULL
    AND rel_role_1."role" COLLATE BINARY = 'admin'
  UNION ALL
  SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_3
  CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
  WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
    AND rel_belongs_to_4."document_id" IS NOT NULL
    AND rel_role_3."role" COLLATE BINARY = 'editor'
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_2 | params: 1
SELECT rel_belongs_to_2."document_id" COLLATE BINARY AS v0
FROM "project_roles" AS rel_role_1
CROSS JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
  AND rel_belongs_to_2."document_id" IS NOT NULL
  AND rel_role_1."role" COLLATE BINARY = 'admin'
UNION ALL
SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
FROM "project_roles" AS rel_role_3
CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
  AND rel_belongs_to_4."document_id" IS NOT NULL
  AND rel_role_3."role" COLLATE BINARY = 'editor'

-- op: sql_exists_3 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_1
      JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
      WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
        AND rel_belongs_to_2."document_id" COLLATE BINARY = c.id
        AND rel_role_1."role" COLLATE BINARY = 'admin'
    )
    OR EXISTS (
      SELECT 1
      FROM "project_roles" AS rel_role_3
      JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
      WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
        AND rel_belongs_to_4."document_id" COLLATE BINARY = c.id
        AND rel_role_3."role" COLLATE BINARY = 'editor'
    ))
)

-- op: sql_enumerate_4 | params: 2
SELECT d.v0 FROM (
  SELECT rel_belongs_to_2."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_1
  CROSS JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
    AND rel_belongs_to_2."document_id" IS NOT NULL
    AND rel_role_1."role" COLLATE BINARY = 'admin'
  UNION ALL
  SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_3
  CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
  WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
    AND rel_belongs_to_4."document_id" IS NOT NULL
    AND rel_role_3."role" COLLATE BINARY = 'editor'
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: query_5 | params: 1
SELECT DISTINCT v0
FROM (
  SELECT rel_belongs_to_2."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_1
  CROSS JOIN "project_documents" AS rel_belongs_to_2 ON rel_belongs_to_2."project_id" COLLATE BINARY = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
    AND rel_role_1."role" COLLATE BINARY = 'admin'
    AND rel_belongs_to_2."document_id" IS NOT NULL
  UNION ALL
  SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_3
  CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_3."project_id"
  WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
    AND rel_role_3."role" COLLATE BINARY = 'editor'
    AND rel_belongs_to_4."document_id" IS NOT NULL
    AND NOT EXISTS (
      SELECT 1
      FROM "document_blocks" AS rel_blocked_5
      WHERE rel_blocked_5."document_id" COLLATE BINARY = rel_belongs_to_4."document_id"
    )
) AS matches

-- op: query_6 | params: 1
SELECT DISTINCT v0
FROM (
  SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_1
  CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
    AND rel_role_1."role" COLLATE BINARY = 'admin'
    AND rel_belongs_to_4."document_id" IS NOT NULL
  UNION ALL
  SELECT rel_belongs_to_5."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_2
  CROSS JOIN "project_documents" AS rel_belongs_to_5 ON rel_belongs_to_5."project_id" COLLATE BINARY = rel_role_2."project_id"
  WHERE rel_role_2."actor_id" COLLATE BINARY = ?1
    AND rel_role_2."role" COLLATE BINARY = 'admin'
    AND rel_belongs_to_5."document_id" IS NOT NULL
  UNION ALL
  SELECT rel_belongs_to_6."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_3
  CROSS JOIN "project_documents" AS rel_belongs_to_6 ON rel_belongs_to_6."project_id" COLLATE BINARY = rel_role_3."project_id"
  WHERE rel_role_3."actor_id" COLLATE BINARY = ?1
    AND rel_role_3."role" COLLATE BINARY = 'editor'
    AND rel_belongs_to_6."document_id" IS NOT NULL
) AS matches

-- op: query_7 | params: 1
SELECT DISTINCT v0
FROM (
  SELECT rel_belongs_to_3."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_1
  CROSS JOIN "project_documents" AS rel_belongs_to_3 ON rel_belongs_to_3."project_id" COLLATE BINARY = rel_role_1."project_id"
  WHERE rel_role_1."actor_id" COLLATE BINARY = ?1
    AND rel_role_1."role" COLLATE BINARY = 'admin'
    AND rel_belongs_to_3."document_id" IS NOT NULL
  UNION ALL
  SELECT rel_belongs_to_4."document_id" COLLATE BINARY AS v0
  FROM "project_roles" AS rel_role_2
  CROSS JOIN "project_documents" AS rel_belongs_to_4 ON rel_belongs_to_4."project_id" COLLATE BINARY = rel_role_2."project_id"
  WHERE rel_role_2."actor_id" COLLATE BINARY = ?1
    AND rel_role_2."role" COLLATE BINARY = 'editor''s'
    AND rel_belongs_to_4."document_id" IS NOT NULL
) AS matches

-- op: query_8 | params: 0
SELECT DISTINCT v0
FROM (
  SELECT rel_assignment_1."project_id" COLLATE BINARY AS v0
  FROM "assignments" AS rel_assignment_1
  WHERE rel_assignment_1."project_id" IS NOT NULL
    AND rel_assignment_1."role" COLLATE BINARY = 'admin'
    AND rel_assignment_1."state" COLLATE BINARY = 'active'
  UNION ALL
  SELECT rel_assignment_2."project_id" COLLATE BINARY AS v0
  FROM "assignments" AS rel_assignment_2
  WHERE rel_assignment_2."project_id" IS NOT NULL
    AND rel_assignment_2."role" COLLATE BINARY = 'editor'
    AND rel_assignment_2."state" COLLATE BINARY = 'pending'
) AS matches

-- op: query_9 | params: 1
SELECT DISTINCT v0
FROM (
  SELECT rel_rank_1."project_id" COLLATE BINARY AS v0
  FROM "project_labels" AS rel_rank_1
  WHERE rel_rank_1."project_id" IS NOT NULL
    AND rel_rank_1."actor_id" COLLATE BINARY = ?1
    AND rel_rank_1."label" COLLATE BINARY = '1'
  UNION ALL
  SELECT rel_rank_2."project_id" COLLATE BINARY AS v0
  FROM "project_levels" AS rel_rank_2
  WHERE rel_rank_2."project_id" IS NOT NULL
    AND rel_rank_2."actor_id" COLLATE BINARY = ?1
    AND rel_rank_2."level" = 1
) AS matches
