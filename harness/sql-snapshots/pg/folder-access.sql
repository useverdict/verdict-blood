-- op: query_0 | params: 2
WITH RECURSIVE rel_has_access_1 AS (
  SELECT $1::text COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_2."parent" COLLATE "C" AS c1
  FROM rel_has_access_1
  JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE "C" = rel_has_access_1.c1
  WHERE rel_has_access_1.c0 COLLATE "C" = $1::text
    AND rel_parent_2."parent" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "grants" AS rel_grant_3
  JOIN rel_has_access_1 ON rel_grant_3."folder" COLLATE "C" = rel_has_access_1.c1
  WHERE rel_grant_3."actor" COLLATE "C" = $1::text
)

-- op: query_1 | params: 2
WITH RECURSIVE rel_has_access_1 AS (
  SELECT $1::text COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_2."parent" COLLATE "C" AS c1
  FROM rel_has_access_1
  JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE "C" = rel_has_access_1.c1
  WHERE rel_has_access_1.c0 COLLATE "C" = $1::text
    AND rel_parent_2."parent" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "grants" AS rel_grant_3
  JOIN rel_has_access_1 ON rel_grant_3."folder" COLLATE "C" = rel_has_access_1.c1
  WHERE rel_grant_3."actor" COLLATE "C" = $1::text
)

-- op: query_2 | params: 1
WITH RECURSIVE rel_has_access_1 AS (
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."folder" COLLATE "C" AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."folder" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
  FROM rel_has_access_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_access_1.c1
  WHERE rel_has_access_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
)
SELECT DISTINCT rel_has_access_1.c1 COLLATE "C" AS v0
FROM rel_has_access_1
