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
rel_readable_1_parents AS (
  WITH RECURSIVE rel_readable_1_levels AS (
    SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1, 0 AS depth
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1, rel_readable_1.depth + 1 AS depth
    FROM rel_readable_1_levels AS rel_readable_1
    JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_3."child" IS NOT NULL
      AND rel_readable_1.depth + 1 < (
      SELECT count(*) FROM rel_readable_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1, NULL::text AS p0, NULL::text AS p1, 0 AS rule_id, rel_grant_2."actor" COLLATE "C" AS v0, rel_grant_2."resource" COLLATE "C" AS v1, NULL::text AS v2, NULL::text AS v3
    FROM "grants" AS rel_grant_2
    WHERE rel_grant_2."resource" IS NOT NULL
      AND rel_grant_2."actor" COLLATE "C" = $1::text
    UNION ALL
    SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1, rel_readable_1.c0 AS p0, rel_readable_1.c1 AS p1, 1 AS rule_id, NULL::text AS v0, NULL::text AS v1, rel_parent_3."child" COLLATE "C" AS v2, rel_parent_3."parent" COLLATE "C" AS v3
    FROM rel_readable_1
    JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
    WHERE rel_readable_1.c0 COLLATE "C" = $1::text
      AND rel_parent_3."child" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_readable_1_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(array_to_json(steps),'[]'::json) AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_readable_1_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_readable_1_parents AS e WHERE e.choice = 1 AND e.c0 = rel_readable_1.c0 AND e.c1 = rel_readable_1.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_readable_1_trail AS t JOIN rel_readable_1_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT array_agg(step ORDER BY position) FROM (
            SELECT part[n] AS step, min(ARRAY[-pos,n]) AS position FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN ARRAY[jsonb_build_object('predicate','grant','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',picked.v0), jsonb_build_object('kind','identity','entityType','Document','id',picked.v1))), jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',picked.c0), jsonb_build_object('kind','identity','entityType','Document','id',picked.c1)))] WHEN 1 THEN ARRAY[jsonb_build_object('predicate','parent','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','Document','id',picked.v2), jsonb_build_object('kind','identity','entityType','Document','id',picked.v3))), jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',picked.c0), jsonb_build_object('kind','identity','entityType','Document','id',picked.c1)))] END AS part FROM rel_readable_1_trail AS t JOIN rel_readable_1_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN generate_subscripts(part,1) AS n GROUP BY part[n]
          ) AS ordered
        ) AS v0
        FROM rel_readable_1
        WHERE rel_readable_1.c1 COLLATE "C" = $2::text LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof
