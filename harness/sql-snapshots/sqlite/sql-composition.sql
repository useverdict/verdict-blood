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
rel_readable_1_parents AS (
  WITH RECURSIVE rel_readable_1_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1, 0 AS depth
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1, rel_readable_1.depth + 1 AS depth
    FROM rel_readable_1_levels AS rel_readable_1
    CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_3."child" IS NOT NULL
      AND rel_readable_1.depth + 1 < (
      SELECT count(*) FROM rel_readable_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_grant_2."actor" COLLATE BINARY AS v0, rel_grant_2."resource" COLLATE BINARY AS v1, NULL AS v2, NULL AS v3
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1, rel_readable_1.c0 AS p0, rel_readable_1.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, rel_parent_3."child" COLLATE BINARY AS v2, rel_parent_3."parent" COLLATE BINARY AS v3
    FROM rel_readable_1
    CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE BINARY = ?1
      AND rel_parent_3."child" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_readable_1_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_readable_1_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_readable_1_parents AS e WHERE e.choice = 1 AND e.c0 = rel_readable_1.c0 AND e.c1 = rel_readable_1.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_readable_1_trail AS t JOIN rel_readable_1_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','grant','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0), json_object('kind','identity','entityType','Document','id',picked.v1))), json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','Document','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','parent','terms',json_array(json_object('kind','identity','entityType','Document','id',picked.v2), json_object('kind','identity','entityType','Document','id',picked.v3))), json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','Document','id',picked.c1)))) END AS part FROM rel_readable_1_trail AS t JOIN rel_readable_1_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0
        FROM rel_readable_1
        WHERE rel_readable_1.c1 COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof
