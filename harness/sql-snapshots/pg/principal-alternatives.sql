-- op: query_0 | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "user_grants" AS rel_grantee_1
  WHERE rel_grantee_1."user_id" COLLATE "C" = $1::text
    AND rel_grantee_1."document_id" COLLATE "C" = $2::text
)

-- op: query_1 | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "service_grants" AS rel_grantee_1
  WHERE rel_grantee_1."service_id" COLLATE "C" = $1::text
    AND rel_grantee_1."document_id" COLLATE "C" = $2::text
)

-- op: query_2 | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "service_grants" AS rel_grantee_1
  WHERE rel_grantee_1."service_id" COLLATE "C" = $1::text
    AND rel_grantee_1."document_id" COLLATE "C" = $2::text
)
