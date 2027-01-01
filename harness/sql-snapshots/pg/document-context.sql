-- op: query_0 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "document_owners" AS rel_owner_1
  CROSS JOIN unnest($1::text[]) AS rel_authenticated_2(c0)
  WHERE rel_owner_1."document_id" COLLATE "C" = $2::text
    AND rel_owner_1."owner_id" COLLATE "C" = $3::text
    AND rel_authenticated_2.c0 COLLATE "C" = $3::text
)

-- op: query_1 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "document_owners" AS rel_owner_1
  CROSS JOIN unnest($1::text[]) AS rel_authenticated_2(c0)
  WHERE rel_owner_1."document_id" COLLATE "C" = $2::text
    AND rel_owner_1."owner_id" COLLATE "C" = $3::text
    AND rel_authenticated_2.c0 COLLATE "C" = $3::text
)
