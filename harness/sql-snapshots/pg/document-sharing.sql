-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE "C" = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE "C" = $1::text
        AND rel_is_member_2."user_id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE "C" = $1::text
        AND rel_shared_with_3."user_id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE "C" = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE "C" = $1::text
        AND rel_is_member_2."user_id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE "C" = $1::text
        AND rel_shared_with_3."user_id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE "C" = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE "C" = $1::text
        AND rel_is_member_2."user_id" COLLATE "C" = $2::text
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE "C" = $1::text
        AND rel_shared_with_3."user_id" COLLATE "C" = $2::text
    ))
) AS allowed

-- op: filter_3 | params: 1
SELECT rel_in_workspace_2."id" COLLATE "C" AS v0
FROM "workspace_members" AS rel_is_member_1
JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE "C" = rel_is_member_1."workspace_id"
WHERE rel_is_member_1."user_id" COLLATE "C" = $1::text
  AND rel_in_workspace_2."id" IS NOT NULL
UNION ALL
SELECT rel_shared_with_3."document_id" COLLATE "C" AS v0
FROM "document_shares" AS rel_shared_with_3
WHERE rel_shared_with_3."document_id" IS NOT NULL
  AND rel_shared_with_3."user_id" COLLATE "C" = $1::text

-- op: enumerate_4 | params: 1
SELECT rel_in_workspace_2."id" COLLATE "C" AS v0
FROM "workspace_members" AS rel_is_member_1
JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE "C" = rel_is_member_1."workspace_id"
WHERE rel_is_member_1."user_id" COLLATE "C" = $1::text
  AND rel_in_workspace_2."id" IS NOT NULL
UNION ALL
SELECT rel_shared_with_3."document_id" COLLATE "C" AS v0
FROM "document_shares" AS rel_shared_with_3
WHERE rel_shared_with_3."document_id" IS NOT NULL
  AND rel_shared_with_3."user_id" COLLATE "C" = $1::text

-- op: sql_exists_5 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "documents" AS rel_in_workspace_1
      JOIN "workspace_members" AS rel_is_member_2 ON rel_is_member_2."workspace_id" COLLATE "C" = rel_in_workspace_1."workspace_id"
      WHERE rel_in_workspace_1."id" COLLATE "C" = c.id
        AND rel_is_member_2."user_id" COLLATE "C" = $1::text
    )
    OR EXISTS (
      SELECT 1
      FROM "document_shares" AS rel_shared_with_3
      WHERE rel_shared_with_3."document_id" COLLATE "C" = c.id
        AND rel_shared_with_3."user_id" COLLATE "C" = $1::text
    ))
)

-- op: sql_enumerate_6 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_workspace_2."id" COLLATE "C" AS v0
  FROM "workspace_members" AS rel_is_member_1
  JOIN "documents" AS rel_in_workspace_2 ON rel_in_workspace_2."workspace_id" COLLATE "C" = rel_is_member_1."workspace_id"
  WHERE rel_is_member_1."user_id" COLLATE "C" = $1::text
    AND rel_in_workspace_2."id" IS NOT NULL
  UNION ALL
  SELECT rel_shared_with_3."document_id" COLLATE "C" AS v0
  FROM "document_shares" AS rel_shared_with_3
  WHERE rel_shared_with_3."document_id" IS NOT NULL
    AND rel_shared_with_3."user_id" COLLATE "C" = $1::text
) AS d WHERE d.v0 = ANY($2::text[])
