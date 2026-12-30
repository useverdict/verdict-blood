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
  SELECT ?1 COLLATE BINARY AS c0, rel_grant_2."resource" COLLATE BINARY AS c1, json_insert(json_array(json_object('predicate','grant','terms',json_array(json_object('kind','identity','entityType','User','id',rel_grant_2."actor"), json_object('kind','identity','entityType','Document','id',rel_grant_2."resource")))),'$[#]',json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',?1 COLLATE BINARY), json_object('kind','identity','entityType','Document','id',rel_grant_2."resource" COLLATE BINARY)))) AS steps
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1 FROM json_each(json_array(json_object('predicate','grant','terms',json_array(json_object('kind','identity','entityType','User','id',rel_grant_2."actor"), json_object('kind','identity','entityType','Document','id',rel_grant_2."resource"))))) WHERE value = json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',?1 COLLATE BINARY), json_object('kind','identity','entityType','Document','id',rel_grant_2."resource" COLLATE BINARY)))
    )
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_parent_3."child" COLLATE BINARY AS c1, json_insert((
    SELECT json_group_array(json(step)) FROM (
      SELECT step FROM (
        SELECT value AS step, printf('%010d:%010d',0,key) AS position FROM json_each(rel_readable_1.steps) UNION ALL SELECT value AS step, printf('%010d:%010d',1,key) AS position FROM json_each(json_array(json_object('predicate','parent','terms',json_array(json_object('kind','identity','entityType','Document','id',rel_parent_3."child"), json_object('kind','identity','entityType','Document','id',rel_parent_3."parent")))))
      ) AS history GROUP BY step ORDER BY min(position)
    ) AS ordered
  ),'$[#]',json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',?1 COLLATE BINARY), json_object('kind','identity','entityType','Document','id',rel_parent_3."child" COLLATE BINARY)))) AS steps
  FROM rel_readable_1
  CROSS JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE BINARY = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE BINARY = ?1
    AND rel_parent_3."child" IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM json_each(rel_readable_1.steps) WHERE value = json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',?1 COLLATE BINARY), json_object('kind','identity','entityType','Document','id',rel_parent_3."child" COLLATE BINARY)))
    )
    AND NOT EXISTS (
      SELECT 1 FROM json_each(json_array(json_object('predicate','parent','terms',json_array(json_object('kind','identity','entityType','Document','id',rel_parent_3."child"), json_object('kind','identity','entityType','Document','id',rel_parent_3."parent"))))) WHERE value = json_object('predicate','readable','terms',json_array(json_object('kind','identity','entityType','User','id',?1 COLLATE BINARY), json_object('kind','identity','entityType','Document','id',rel_parent_3."child" COLLATE BINARY)))
    )
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT rel_readable_1.steps AS steps
      FROM rel_readable_1
      WHERE rel_readable_1.c1 COLLATE BINARY = ?2
    ) AS paths ORDER BY json_array_length(steps), steps LIMIT 1
  ) AS steps
) AS proof
