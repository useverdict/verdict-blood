-- op: query_0 | params: 0
SELECT DISTINCT rel_secret_1."id" COLLATE "C" AS v0
FROM "secrets" AS rel_secret_1
WHERE rel_secret_1."id" IS NOT NULL
  AND rel_secret_1."env_id" IS NOT NULL
  AND rel_secret_1."archived" = false

-- op: query_1 | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "secrets" AS rel_secret_1
  WHERE rel_secret_1."env_id" IS NOT NULL
    AND rel_secret_1."id" COLLATE "C" = $1::text
    AND rel_secret_1."archived" = false
)
