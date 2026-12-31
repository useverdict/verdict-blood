-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE BINARY = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE BINARY = ?1
        AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE BINARY = ?1
        AND rel_shared_with_3."user_id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE BINARY = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE BINARY = ?1
        AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE BINARY = ?1
        AND rel_shared_with_3."user_id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE BINARY = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE BINARY = ?1
        AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE BINARY = ?1
        AND rel_shared_with_3."user_id" COLLATE BINARY = ?2
    ))
) AS allowed

-- op: filter_3 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_2."id" COLLATE BINARY AS v0
  FROM "workspace_members" AS rel_is_member_1
  CROSS JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE BINARY = rel_is_member_1."workspace_id"
  WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
    AND rel_in_workspace_2."id" IS NOT NULL
  UNION ALL
  SELECT rel_shared_with_3."document_id" COLLATE BINARY AS v0
  FROM "document_shares" AS rel_shared_with_3
  WHERE rel_shared_with_3."document_id" IS NOT NULL
    AND rel_shared_with_3."user_id" COLLATE BINARY = ?1
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_4 | params: 1
SELECT rel_in_workspace_2."id" COLLATE BINARY AS v0
FROM "workspace_members" AS rel_is_member_1
CROSS JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE BINARY = rel_is_member_1."workspace_id"
WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
  AND rel_in_workspace_2."id" IS NOT NULL
UNION ALL
SELECT rel_shared_with_3."document_id" COLLATE BINARY AS v0
FROM "document_shares" AS rel_shared_with_3
WHERE rel_shared_with_3."document_id" IS NOT NULL
  AND rel_shared_with_3."user_id" COLLATE BINARY = ?1

-- op: sql_exists_5 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE BINARY = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE BINARY = c.id
        AND rel_is_member_2."user_id" COLLATE BINARY = ?1
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE BINARY = c.id
        AND rel_shared_with_3."user_id" COLLATE BINARY = ?1
    ))
)

-- op: sql_enumerate_6 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_2."id" COLLATE BINARY AS v0
  FROM "workspace_members" AS rel_is_member_1
  CROSS JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE BINARY = rel_is_member_1."workspace_id"
  WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
    AND rel_in_workspace_2."id" IS NOT NULL
  UNION ALL
  SELECT rel_shared_with_3."document_id" COLLATE BINARY AS v0
  FROM "document_shares" AS rel_shared_with_3
  WHERE rel_shared_with_3."document_id" IS NOT NULL
    AND rel_shared_with_3."user_id" COLLATE BINARY = ?1
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
