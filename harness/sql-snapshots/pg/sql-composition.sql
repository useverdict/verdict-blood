-- op: authorize_0 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT $1::text COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
    UNION
    SELECT $1::text COLLATE "C" AS c0, rel_parent_2."parent" COLLATE "C" AS c1
    FROM rel_readable_1
    JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "grants" AS rel_grant_3
      JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE "C" = rel_readable_1.c1
      WHERE rel_grant_3."actor" COLLATE "C" = $1::text
    )
  EXCEPT (
    SELECT 1
    WHERE 'alice' COLLATE "C" = $1::text
      AND 'blocked' COLLATE "C" = $2::text
  )
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT $1::text COLLATE "C" AS c0, $2::text COLLATE "C" AS c1
    UNION
    SELECT $1::text COLLATE "C" AS c0, rel_parent_2."parent" COLLATE "C" AS c1
    FROM rel_readable_1
    JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "grants" AS rel_grant_3
      JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE "C" = rel_readable_1.c1
      WHERE rel_grant_3."actor" COLLATE "C" = $1::text
    )
  EXCEPT (
    SELECT 1
    WHERE 'alice' COLLATE "C" = $1::text
      AND 'blocked' COLLATE "C" = $2::text
  )
) AS allowed

-- op: filter_2 | params: 1
WITH RECURSIVE rel_readable_1 AS (
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
  FROM rel_readable_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
)
SELECT rel_readable_1.c1 COLLATE "C" AS v0
FROM rel_readable_1
EXCEPT (
  SELECT 'blocked'::text COLLATE "C" AS v0
  WHERE 'alice' COLLATE "C" = $1::text
)

-- op: enumerate_3 | params: 1
WITH RECURSIVE rel_readable_1 AS (
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
  FROM rel_readable_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
)
SELECT rel_readable_1.c1 COLLATE "C" AS v0
FROM rel_readable_1
EXCEPT (
  SELECT 'blocked'::text COLLATE "C" AS v0
  WHERE 'alice' COLLATE "C" = $1::text
)

-- op: sql_exists_4 | params: 1
EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT $1::text COLLATE "C" AS c0, c.id COLLATE "C" AS c1
    UNION
    SELECT $1::text COLLATE "C" AS c0, rel_parent_2."parent" COLLATE "C" AS c1
    FROM rel_readable_1
    JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "grants" AS rel_grant_3
      JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE "C" = rel_readable_1.c1
      WHERE rel_grant_3."actor" COLLATE "C" = $1::text
    )
  EXCEPT (
    SELECT 1
    WHERE 'alice' COLLATE "C" = $1::text
      AND 'blocked' COLLATE "C" = c.id
  )
)

-- op: sql_enumerate_5 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
    FROM rel_readable_1
    JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT rel_readable_1.c1 COLLATE "C" AS v0
  FROM rel_readable_1
  EXCEPT (
    SELECT 'blocked'::text COLLATE "C" AS v0
    WHERE 'alice' COLLATE "C" = $1::text
  )
) AS d WHERE d.v0 = ANY($2::text[])

-- op: query_6 | params: 1
WITH RECURSIVE rel_readable_1 AS (
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
  FROM rel_readable_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
)
SELECT DISTINCT rel_readable_1.c1 COLLATE "C" AS v0
FROM rel_readable_1

-- op: prove_7 | params: 2
WITH RECURSIVE rel_readable_1 AS (
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1
  FROM rel_readable_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
),
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_build_array(('rel_readable_1:' || json_build_array(CAST(rel_readable_1.c0 AS text), CAST(rel_readable_1.c1 AS text))::text)) AS premises
  FROM rel_readable_1
  WHERE rel_readable_1.c1 COLLATE "C" = $2::text LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_readable_1:' || json_build_array(CAST($1::text COLLATE "C" AS text), CAST(rel_grant_2."resource" COLLATE "C" AS text))::text) AS vertex, json_build_array(json_build_array('grant', 'User', rel_grant_2."actor", 'Document', rel_grant_2."resource"), json_build_array('readable', 'User', $1::text COLLATE "C", 'Document', rel_grant_2."resource" COLLATE "C")) AS premises
FROM "grants" AS rel_grant_2
WHERE rel_grant_2."resource" IS NOT NULL
  AND rel_grant_2."actor" COLLATE "C" = $1::text
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_readable_1:' || json_build_array(CAST($1::text COLLATE "C" AS text), CAST(rel_parent_3."child" COLLATE "C" AS text))::text) AS vertex, json_build_array(('rel_readable_1:' || json_build_array(CAST(rel_readable_1.c0 AS text), CAST(rel_readable_1.c1 AS text))::text), json_build_array('parent', 'Document', rel_parent_3."child", 'Document', rel_parent_3."parent"), json_build_array('readable', 'User', $1::text COLLATE "C", 'Document', rel_parent_3."child" COLLATE "C")) AS premises
FROM rel_readable_1
JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
WHERE rel_readable_1.c0 COLLATE "C" = $1::text
  AND rel_parent_3."child" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
