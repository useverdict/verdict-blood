-- op: query_0 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "document_owners" AS rel_owner_1
  CROSS JOIN json_each(?1) AS ctx2_j0
  WHERE rel_owner_1."document_id" COLLATE BINARY = ?2
    AND rel_owner_1."owner_id" COLLATE BINARY = ?3
    AND ctx2_j0.value COLLATE BINARY = ?3
)

-- op: query_1 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "document_owners" AS rel_owner_1
  CROSS JOIN json_each(?1) AS ctx2_j0
  WHERE rel_owner_1."document_id" COLLATE BINARY = ?2
    AND rel_owner_1."owner_id" COLLATE BINARY = ?3
    AND ctx2_j0.value COLLATE BINARY = ?3
)
