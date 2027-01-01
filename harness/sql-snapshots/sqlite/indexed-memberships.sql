-- op: query_0 | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "visible_memberships" AS rel_member_1
  WHERE rel_member_1."user_id" COLLATE BINARY = ?1
    AND rel_member_1."team_id" COLLATE BINARY = ?2
)

-- op: query_1 | params: 1
SELECT DISTINCT rel_member_1."team_id" COLLATE BINARY AS v0
FROM "visible_memberships" AS rel_member_1
WHERE rel_member_1."team_id" IS NOT NULL
  AND rel_member_1."user_id" COLLATE BINARY = ?1
