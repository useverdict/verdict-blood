-- op: authorize_0 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT ?1 COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_2."parent" COLLATE BINARY AS c1
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1 FROM (
    SELECT 1
    WHERE EXISTS (
        SELECT 1
        FROM "grants" AS rel_grant_3
        JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE BINARY = rel_readable_1.c1
        WHERE rel_grant_3."actor" COLLATE BINARY = ?1
      )
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    WHERE 'alice' COLLATE BINARY = ?1
      AND 'blocked' COLLATE BINARY = ?2
  ) AS denied
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT ?1 COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_2."parent" COLLATE BINARY AS c1
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1 FROM (
    SELECT 1
    WHERE EXISTS (
        SELECT 1
        FROM "grants" AS rel_grant_3
        JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE BINARY = rel_readable_1.c1
        WHERE rel_grant_3."actor" COLLATE BINARY = ?1
      )
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    WHERE 'alice' COLLATE BINARY = ?1
      AND 'blocked' COLLATE BINARY = ?2
  ) AS denied
) AS allowed

-- op: filter_2 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT v0 FROM (
    SELECT rel_readable_1.c1 COLLATE BINARY AS v0
    FROM rel_readable_1
  ) AS granted
  EXCEPT
  SELECT v0 FROM (
    SELECT 'blocked' COLLATE BINARY AS v0
    WHERE 'alice' COLLATE BINARY = ?1
  ) AS denied
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_3 | params: 1
WITH RECURSIVE rel_readable_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1
  FROM rel_readable_1
  CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE BINARY = ?1
    AND rel_parent_3."child" IS NOT NULL
)
SELECT v0 FROM (
  SELECT rel_readable_1.c1 COLLATE BINARY AS v0
  FROM rel_readable_1
) AS granted
EXCEPT
SELECT v0 FROM (
  SELECT 'blocked' COLLATE BINARY AS v0
  WHERE 'alice' COLLATE BINARY = ?1
) AS denied

-- op: sql_exists_4 | params: 1
EXISTS (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT ?1 COLLATE BINARY AS c0, c.id COLLATE BINARY AS c1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_2."parent" COLLATE BINARY AS c1
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_2 ON rel_parent_2."child" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_2."parent" IS NOT NULL
  )
  SELECT 1 FROM (
    SELECT 1
    WHERE EXISTS (
        SELECT 1
        FROM "grants" AS rel_grant_3
        JOIN rel_readable_1 ON rel_grant_3."resource" COLLATE BINARY = rel_readable_1.c1
        WHERE rel_grant_3."actor" COLLATE BINARY = ?1
      )
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    WHERE 'alice' COLLATE BINARY = ?1
      AND 'blocked' COLLATE BINARY = c.id
  ) AS denied
)

-- op: sql_enumerate_5 | params: 2
SELECT d.v0 FROM (
  WITH RECURSIVE rel_readable_1 AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT v0 FROM (
    SELECT rel_readable_1.c1 COLLATE BINARY AS v0
    FROM rel_readable_1
  ) AS granted
  EXCEPT
  SELECT v0 FROM (
    SELECT 'blocked' COLLATE BINARY AS v0
    WHERE 'alice' COLLATE BINARY = ?1
  ) AS denied
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: query_6 | params: 1
WITH RECURSIVE rel_readable_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1
  FROM rel_readable_1
  CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE BINARY = ?1
    AND rel_parent_3."child" IS NOT NULL
)
SELECT DISTINCT rel_readable_1.c1 COLLATE BINARY AS v0
FROM rel_readable_1

-- op: prove_7 | params: 2
WITH RECURSIVE rel_readable_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1
  FROM rel_readable_1
  CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE BINARY = ?1
    AND rel_parent_3."child" IS NOT NULL
),
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_readable_1:' || json_array(CAST(rel_readable_1.c0 AS text), CAST(rel_readable_1.c1 AS text)))) AS premises
  FROM rel_readable_1
  WHERE rel_readable_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_readable_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_grant_2."resource" COLLATE BINARY AS text))) AS vertex, json_array(json_array('grant', 'User', rel_grant_2."actor", 'Document', rel_grant_2."resource"), json_array('readable', 'User', ?1 COLLATE BINARY, 'Document', rel_grant_2."resource" COLLATE BINARY)) AS premises
FROM "grants" AS rel_grant_2
WHERE rel_grant_2."resource" IS NOT NULL
  AND rel_grant_2."actor" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_readable_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_parent_3."child" COLLATE BINARY AS text))) AS vertex, json_array(('rel_readable_1:' || json_array(CAST(rel_readable_1.c0 AS text), CAST(rel_readable_1.c1 AS text))), json_array('parent', 'Document', rel_parent_3."child", 'Document', rel_parent_3."parent"), json_array('readable', 'User', ?1 COLLATE BINARY, 'Document', rel_parent_3."child" COLLATE BINARY)) AS premises
FROM rel_readable_1
CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
WHERE rel_readable_1.c0 COLLATE BINARY = ?1
  AND rel_parent_3."child" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
