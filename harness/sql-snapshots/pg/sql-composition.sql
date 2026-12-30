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
  SELECT $1::text COLLATE "C" AS c0, rel_grant_2."resource" COLLATE "C" AS c1, array_append(array_append(NULL::jsonb[],jsonb_build_object('predicate','grant','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',rel_grant_2."actor"), jsonb_build_object('kind','identity','entityType','Document','id',rel_grant_2."resource")))),jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',$1::text COLLATE "C"), jsonb_build_object('kind','identity','entityType','Document','id',rel_grant_2."resource" COLLATE "C")))) AS steps
  FROM "grants" AS rel_grant_2
  WHERE rel_grant_2."resource" IS NOT NULL
    AND rel_grant_2."actor" COLLATE "C" = $1::text
    AND NOT (jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',$1::text COLLATE "C"), jsonb_build_object('kind','identity','entityType','Document','id',rel_grant_2."resource" COLLATE "C"))) = ANY(array_append(NULL::jsonb[],jsonb_build_object('predicate','grant','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',rel_grant_2."actor"), jsonb_build_object('kind','identity','entityType','Document','id',rel_grant_2."resource"))))))
  UNION
  SELECT $1::text COLLATE "C" AS c0, rel_parent_3."child" COLLATE "C" AS c1, array_append(ARRAY(
    SELECT step FROM unnest(rel_readable_1.steps || array_append(NULL::jsonb[],jsonb_build_object('predicate','parent','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."child"), jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."parent"))))) WITH ORDINALITY AS history(step, position) GROUP BY step ORDER BY min(position)
  ),jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',$1::text COLLATE "C"), jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."child" COLLATE "C")))) AS steps
  FROM rel_readable_1
  JOIN "parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_readable_1.c1
  WHERE rel_readable_1.c0 COLLATE "C" = $1::text
    AND rel_parent_3."child" IS NOT NULL
    AND NOT (jsonb_build_object('predicate','readable','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','User','id',$1::text COLLATE "C"), jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."child" COLLATE "C"))) = ANY(rel_readable_1.steps || array_append(NULL::jsonb[],jsonb_build_object('predicate','parent','terms',jsonb_build_array(jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."child"), jsonb_build_object('kind','identity','entityType','Document','id',rel_parent_3."parent"))))))
)
SELECT steps IS NOT NULL AS value, COALESCE(array_to_json(steps),'[]'::json) AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT rel_readable_1.steps AS steps
      FROM rel_readable_1
      WHERE rel_readable_1.c1 COLLATE "C" = $2::text
    ) AS paths ORDER BY cardinality(steps), steps LIMIT 1
  ) AS steps
) AS proof
