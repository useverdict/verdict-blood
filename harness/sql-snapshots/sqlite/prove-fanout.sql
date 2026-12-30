-- op: diamond | params: 2
WITH RECURSIVE rel_reach_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_2
  CROSS JOIN "edge" AS rel_edge_3
  WHERE rel_origin_2."c0" COLLATE BINARY = ?1
    AND rel_edge_3."c1" IS NOT NULL
    AND rel_edge_3."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM rel_reach_1
  JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
  WHERE rel_reach_1.c0 COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
),
rel_reach_1_parents AS (
  WITH RECURSIVE rel_reach_1_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.depth + 1 AS depth
    FROM rel_reach_1_levels AS rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_reach_1.depth + 1 < (
      SELECT count(*) FROM rel_reach_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_2."c0" COLLATE BINARY AS v0, rel_edge_3."c0" COLLATE BINARY AS v1, rel_edge_3."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.c0 AS p0, rel_reach_1.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_4."c0" COLLATE BINARY AS v3, rel_edge_4."c1" COLLATE BINARY AS v4
    FROM rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_1_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_1_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_1_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_1.c0 AND e.c1 = rel_reach_1.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0
        FROM rel_reach_1
        WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof

-- op: miss | params: 2
WITH RECURSIVE rel_reach_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_2
  CROSS JOIN "edge" AS rel_edge_3
  WHERE rel_origin_2."c0" COLLATE BINARY = ?1
    AND rel_edge_3."c1" IS NOT NULL
    AND rel_edge_3."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM rel_reach_1
  JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
  WHERE rel_reach_1.c0 COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
),
rel_reach_1_parents AS (
  WITH RECURSIVE rel_reach_1_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.depth + 1 AS depth
    FROM rel_reach_1_levels AS rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_reach_1.depth + 1 < (
      SELECT count(*) FROM rel_reach_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_2."c0" COLLATE BINARY AS v0, rel_edge_3."c0" COLLATE BINARY AS v1, rel_edge_3."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.c0 AS p0, rel_reach_1.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_4."c0" COLLATE BINARY AS v3, rel_edge_4."c1" COLLATE BINARY AS v4
    FROM rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_1_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_1_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_1_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_1.c0 AND e.c1 = rel_reach_1.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0
        FROM rel_reach_1
        WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof

-- op: lineage | params: 2
WITH RECURSIVE rel_reach_2 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_3
  CROSS JOIN "edge" AS rel_edge_4
  WHERE rel_origin_3."c0" COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
    AND rel_edge_4."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1
  FROM rel_reach_2
  JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_reach_2.c0 COLLATE BINARY = ?1
    AND rel_edge_5."c1" IS NOT NULL
),
rel_reach_2_parents AS (
  WITH RECURSIVE rel_reach_2_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.depth + 1 AS depth
    FROM rel_reach_2_levels AS rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
      AND rel_reach_2.depth + 1 < (
      SELECT count(*) FROM rel_reach_2
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_3."c0" COLLATE BINARY AS v0, rel_edge_4."c0" COLLATE BINARY AS v1, rel_edge_4."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.c0 AS p0, rel_reach_2.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_5."c0" COLLATE BINARY AS v3, rel_edge_5."c1" COLLATE BINARY AS v4
    FROM rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_2_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v0), json_object('kind','identity','entityType','User','id',winner.v1))), json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v2), json_object('kind','identity','entityType','User','id',winner.v3)))) AS steps FROM (
        SELECT rel_share_1."c0" COLLATE BINARY AS v0, rel_share_1."c1" COLLATE BINARY AS v1, ?1 COLLATE BINARY COLLATE BINARY AS v2, ?2 COLLATE BINARY COLLATE BINARY AS v3
        FROM "share" AS rel_share_1
        WHERE rel_share_1."c0" COLLATE BINARY = ?1
          AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
      UNION ALL
      SELECT (
        SELECT json_group_array(json(step)) FROM (
          SELECT step FROM (
            SELECT value AS step, printf('%010d:%010d',0,key) AS position FROM json_each(winner.v0) UNION ALL SELECT value AS step, printf('%010d:%010d',1,key) AS position FROM json_each(json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v1), json_object('kind','identity','entityType','User','id',winner.v2))))) UNION ALL SELECT value AS step, printf('%010d:%010d',2,key) AS position FROM json_each(json_array(json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v3), json_object('kind','identity','entityType','User','id',winner.v4)))))
          ) AS history GROUP BY step ORDER BY min(position)
        ) AS ordered
      ) AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_2_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_2_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_2.c0 AND e.c1 = rel_reach_2.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0, rel_share_6."c0" COLLATE BINARY AS v1, rel_share_6."c1" COLLATE BINARY AS v2, ?1 COLLATE BINARY COLLATE BINARY AS v3, ?2 COLLATE BINARY COLLATE BINARY AS v4
        FROM rel_reach_2
        JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
        WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths ORDER BY json_array_length(steps) = 0, json_array_length(steps), steps LIMIT 1
  ) AS steps
) AS proof

-- op: direct | params: 2
WITH RECURSIVE rel_reach_2 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_3
  CROSS JOIN "edge" AS rel_edge_4
  WHERE rel_origin_3."c0" COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
    AND rel_edge_4."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1
  FROM rel_reach_2
  JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_reach_2.c0 COLLATE BINARY = ?1
    AND rel_edge_5."c1" IS NOT NULL
),
rel_reach_2_parents AS (
  WITH RECURSIVE rel_reach_2_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.depth + 1 AS depth
    FROM rel_reach_2_levels AS rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
      AND rel_reach_2.depth + 1 < (
      SELECT count(*) FROM rel_reach_2
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_3."c0" COLLATE BINARY AS v0, rel_edge_4."c0" COLLATE BINARY AS v1, rel_edge_4."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.c0 AS p0, rel_reach_2.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_5."c0" COLLATE BINARY AS v3, rel_edge_5."c1" COLLATE BINARY AS v4
    FROM rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_2_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v0), json_object('kind','identity','entityType','User','id',winner.v1))), json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v2), json_object('kind','identity','entityType','User','id',winner.v3)))) AS steps FROM (
        SELECT rel_share_1."c0" COLLATE BINARY AS v0, rel_share_1."c1" COLLATE BINARY AS v1, ?1 COLLATE BINARY COLLATE BINARY AS v2, ?2 COLLATE BINARY COLLATE BINARY AS v3
        FROM "share" AS rel_share_1
        WHERE rel_share_1."c0" COLLATE BINARY = ?1
          AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
      UNION ALL
      SELECT (
        SELECT json_group_array(json(step)) FROM (
          SELECT step FROM (
            SELECT value AS step, printf('%010d:%010d',0,key) AS position FROM json_each(winner.v0) UNION ALL SELECT value AS step, printf('%010d:%010d',1,key) AS position FROM json_each(json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v1), json_object('kind','identity','entityType','User','id',winner.v2))))) UNION ALL SELECT value AS step, printf('%010d:%010d',2,key) AS position FROM json_each(json_array(json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v3), json_object('kind','identity','entityType','User','id',winner.v4)))))
          ) AS history GROUP BY step ORDER BY min(position)
        ) AS ordered
      ) AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_2_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_2_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_2.c0 AND e.c1 = rel_reach_2.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0, rel_share_6."c0" COLLATE BINARY AS v1, rel_share_6."c1" COLLATE BINARY AS v2, ?1 COLLATE BINARY COLLATE BINARY AS v3, ?2 COLLATE BINARY COLLATE BINARY AS v4
        FROM rel_reach_2
        JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
        WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths ORDER BY json_array_length(steps) = 0, json_array_length(steps), steps LIMIT 1
  ) AS steps
) AS proof

-- op: denied | params: 3
WITH RECURSIVE rel_reach_2 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_3
  CROSS JOIN "edge" AS rel_edge_4
  WHERE rel_origin_3."c0" COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
    AND rel_edge_4."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1
  FROM rel_reach_2
  JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_reach_2.c0 COLLATE BINARY = ?1
    AND rel_edge_5."c1" IS NOT NULL
),
rel_reach_2_parents AS (
  WITH RECURSIVE rel_reach_2_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.depth + 1 AS depth
    FROM rel_reach_2_levels AS rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
      AND rel_reach_2.depth + 1 < (
      SELECT count(*) FROM rel_reach_2
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_3."c0" COLLATE BINARY AS v0, rel_edge_4."c0" COLLATE BINARY AS v1, rel_edge_4."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_3
    CROSS JOIN "edge" AS rel_edge_4
    WHERE rel_origin_3."c0" COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_edge_4."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_5."c1" COLLATE BINARY AS c1, rel_reach_2.c0 AS p0, rel_reach_2.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_5."c0" COLLATE BINARY AS v3, rel_edge_5."c1" COLLATE BINARY AS v4
    FROM rel_reach_2
    JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
    WHERE rel_reach_2.c0 COLLATE BINARY = ?1
      AND rel_edge_5."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_2_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
),
rel_reach_7 AS (
  SELECT ?1 COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_8."c0" COLLATE BINARY AS c1
  FROM rel_reach_7
  JOIN "edge" AS rel_edge_8 ON rel_edge_8."c1" COLLATE BINARY = rel_reach_7.c1
  WHERE rel_reach_7.c0 COLLATE BINARY = ?1
    AND rel_edge_8."c0" IS NOT NULL
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v0), json_object('kind','identity','entityType','User','id',winner.v1))), json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v2), json_object('kind','identity','entityType','User','id',winner.v3))), json_object('predicate','allow','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v4), json_object('kind','string','value',winner.v5), json_object('kind','identity','entityType','User','id',winner.v6))), json_object('predicate','authorize','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v7), json_object('kind','string','value',winner.v8), json_object('kind','identity','entityType','User','id',winner.v9)))) AS steps FROM (
        SELECT rel_share_1."c0" COLLATE BINARY AS v0, rel_share_1."c1" COLLATE BINARY AS v1, ?1 COLLATE BINARY COLLATE BINARY AS v2, ?2 COLLATE BINARY COLLATE BINARY AS v3, ?1 COLLATE BINARY COLLATE BINARY AS v4, 'read' COLLATE BINARY COLLATE BINARY AS v5, ?2 COLLATE BINARY COLLATE BINARY AS v6, ?1 COLLATE BINARY AS v7, ?3 COLLATE BINARY AS v8, ?2 COLLATE BINARY AS v9
        FROM "share" AS rel_share_1
        WHERE rel_share_1."c0" COLLATE BINARY = ?1
          AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
      UNION ALL
      SELECT (
        SELECT json_group_array(json(step)) FROM (
          SELECT step FROM (
            SELECT value AS step, printf('%010d:%010d',0,key) AS position FROM json_each(winner.v0) UNION ALL SELECT value AS step, printf('%010d:%010d',1,key) AS position FROM json_each(json_array(json_object('predicate','share','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v1), json_object('kind','identity','entityType','User','id',winner.v2))))) UNION ALL SELECT value AS step, printf('%010d:%010d',2,key) AS position FROM json_each(json_array(json_object('predicate','lineage','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v3), json_object('kind','identity','entityType','User','id',winner.v4))))) UNION ALL SELECT value AS step, printf('%010d:%010d',3,key) AS position FROM json_each(json_array(json_object('predicate','allow','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v5), json_object('kind','string','value',winner.v6), json_object('kind','identity','entityType','User','id',winner.v7))))) UNION ALL SELECT value AS step, printf('%010d:%010d',4,key) AS position FROM json_each(json_array(json_object('predicate','authorize','terms',json_array(json_object('kind','identity','entityType','User','id',winner.v8), json_object('kind','string','value',winner.v9), json_object('kind','identity','entityType','User','id',winner.v10)))))
          ) AS history GROUP BY step ORDER BY min(position)
        ) AS ordered
      ) AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_2_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_2_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_2.c0 AND e.c1 = rel_reach_2.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_2_trail AS t JOIN rel_reach_2_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0, rel_share_6."c0" COLLATE BINARY AS v1, rel_share_6."c1" COLLATE BINARY AS v2, ?1 COLLATE BINARY COLLATE BINARY AS v3, ?2 COLLATE BINARY COLLATE BINARY AS v4, ?1 COLLATE BINARY COLLATE BINARY AS v5, 'read' COLLATE BINARY COLLATE BINARY AS v6, ?2 COLLATE BINARY COLLATE BINARY AS v7, ?1 COLLATE BINARY AS v8, ?3 COLLATE BINARY AS v9, ?2 COLLATE BINARY AS v10
        FROM rel_reach_2
        JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
        WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths WHERE NOT EXISTS (
        SELECT 1
        FROM "edge" AS rel_edge_9
        CROSS JOIN "origin" AS rel_origin_10
        JOIN rel_reach_7 ON rel_edge_9."c1" COLLATE BINARY = rel_reach_7.c1
        WHERE rel_edge_9."c0" COLLATE BINARY = ?1
          AND rel_origin_10."c0" COLLATE BINARY = ?1
      ) ORDER BY json_array_length(steps) = 0, json_array_length(steps), steps LIMIT 1
  ) AS steps
) AS proof
-- op: cycle | params: 2
WITH RECURSIVE rel_reach_1 AS (
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_2
  CROSS JOIN "edge" AS rel_edge_3
  WHERE rel_origin_2."c0" COLLATE BINARY = ?1
    AND rel_edge_3."c1" IS NOT NULL
    AND rel_edge_3."c0" COLLATE BINARY = ?1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM rel_reach_1
  JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
  WHERE rel_reach_1.c0 COLLATE BINARY = ?1
    AND rel_edge_4."c1" IS NOT NULL
),
rel_reach_1_parents AS (
  WITH RECURSIVE rel_reach_1_levels AS (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.depth + 1 AS depth
    FROM rel_reach_1_levels AS rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_reach_1.depth + 1 < (
      SELECT count(*) FROM rel_reach_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.p0, e.p1) AS choice FROM (
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_2."c0" COLLATE BINARY AS v0, rel_edge_3."c0" COLLATE BINARY AS v1, rel_edge_3."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_2
    CROSS JOIN "edge" AS rel_edge_3
    WHERE rel_origin_2."c0" COLLATE BINARY = ?1
      AND rel_edge_3."c1" IS NOT NULL
      AND rel_edge_3."c0" COLLATE BINARY = ?1
    UNION ALL
    SELECT ?1 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_reach_1.c0 AS p0, rel_reach_1.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_4."c0" COLLATE BINARY AS v3, rel_edge_4."c1" COLLATE BINARY AS v4
    FROM rel_reach_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
    WHERE rel_reach_1.c0 COLLATE BINARY = ?1
      AND rel_edge_4."c1" IS NOT NULL
  ) AS e LEFT JOIN (
    SELECT d.c0, d.c1, min(depth) AS depth FROM rel_reach_1_levels AS d GROUP BY d.c0, d.c1
  ) AS d ON d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_reach_1_trail AS (
            SELECT e.c0, e.c1, e.p0, e.p1, 0 AS pos FROM rel_reach_1_parents AS e WHERE e.choice = 1 AND e.c0 = rel_reach_1.c0 AND e.c1 = rel_reach_1.c1 UNION ALL SELECT e.c0, e.c1, e.p0, e.p1, t.pos + 1 FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS e ON e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_reach_1_trail AS t JOIN rel_reach_1_parents AS picked ON picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0
        FROM rel_reach_1
        WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof
-- op: mutual | params: 2
WITH RECURSIVE rel_mirror_1 AS (
  SELECT 1 AS branch, rel_origin_2."c0" COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1
  FROM "origin" AS rel_origin_2
  JOIN "edge" AS rel_edge_3 ON rel_edge_3."c0" COLLATE BINARY = rel_origin_2."c0"
  WHERE rel_edge_3."c1" IS NOT NULL
  UNION
  SELECT 0 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1
  FROM rel_mirror_1
  WHERE rel_mirror_1.branch = 1
  UNION
  SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1
  FROM rel_mirror_1
  JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_mirror_1.c1
  WHERE rel_mirror_1.branch = 1
    AND rel_edge_4."c1" IS NOT NULL
  UNION
  SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1
  FROM rel_mirror_1
  WHERE rel_mirror_1.branch = 0
),
rel_mirror_1_parents AS (
  WITH RECURSIVE rel_mirror_1_levels AS (
    SELECT 1 AS branch, rel_origin_2."c0" COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, 0 AS depth
    FROM "origin" AS rel_origin_2
    JOIN "edge" AS rel_edge_3 ON rel_edge_3."c0" COLLATE BINARY = rel_origin_2."c0"
    WHERE rel_edge_3."c1" IS NOT NULL
    UNION
    SELECT 0 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1, rel_mirror_1.depth + 1 AS depth
    FROM rel_mirror_1_levels AS rel_mirror_1
    WHERE rel_mirror_1.branch = 1
      AND rel_mirror_1.depth + 1 < (
      SELECT count(*) FROM rel_mirror_1
    )
    UNION
    SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_mirror_1.depth + 1 AS depth
    FROM rel_mirror_1_levels AS rel_mirror_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_mirror_1.c1
    WHERE rel_mirror_1.branch = 1
      AND rel_edge_4."c1" IS NOT NULL
      AND rel_mirror_1.depth + 1 < (
      SELECT count(*) FROM rel_mirror_1
    )
    UNION
    SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1, rel_mirror_1.depth + 1 AS depth
    FROM rel_mirror_1_levels AS rel_mirror_1
    WHERE rel_mirror_1.branch = 0
      AND rel_mirror_1.depth + 1 < (
      SELECT count(*) FROM rel_mirror_1
    )
  ) SELECT e.*, row_number() OVER (PARTITION BY e.branch, e.c0, e.c1 ORDER BY e.p0 IS NOT NULL, d.depth, e.rule_id, e.pbranch, e.p0, e.p1) AS choice FROM (
    SELECT 1 AS branch, rel_origin_2."c0" COLLATE BINARY AS c0, rel_edge_3."c1" COLLATE BINARY AS c1, NULL AS pbranch, NULL AS p0, NULL AS p1, 0 AS rule_id, rel_origin_2."c0" COLLATE BINARY AS v0, rel_edge_3."c0" COLLATE BINARY AS v1, rel_edge_3."c1" COLLATE BINARY AS v2, NULL AS v3, NULL AS v4
    FROM "origin" AS rel_origin_2
    JOIN "edge" AS rel_edge_3 ON rel_edge_3."c0" COLLATE BINARY = rel_origin_2."c0"
    WHERE rel_edge_3."c1" IS NOT NULL
    UNION ALL
    SELECT 0 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1, rel_mirror_1.branch AS pbranch, rel_mirror_1.c0 AS p0, rel_mirror_1.c1 AS p1, 1 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, NULL AS v3, NULL AS v4
    FROM rel_mirror_1
    WHERE rel_mirror_1.branch = 1
    UNION ALL
    SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_edge_4."c1" COLLATE BINARY AS c1, rel_mirror_1.branch AS pbranch, rel_mirror_1.c0 AS p0, rel_mirror_1.c1 AS p1, 2 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, rel_edge_4."c0" COLLATE BINARY AS v3, rel_edge_4."c1" COLLATE BINARY AS v4
    FROM rel_mirror_1
    JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_mirror_1.c1
    WHERE rel_mirror_1.branch = 1
      AND rel_edge_4."c1" IS NOT NULL
    UNION ALL
    SELECT 1 AS branch, rel_mirror_1.c0 COLLATE BINARY AS c0, rel_mirror_1.c1 COLLATE BINARY AS c1, rel_mirror_1.branch AS pbranch, rel_mirror_1.c0 AS p0, rel_mirror_1.c1 AS p1, 3 AS rule_id, NULL AS v0, NULL AS v1, NULL AS v2, NULL AS v3, NULL AS v4
    FROM rel_mirror_1
    WHERE rel_mirror_1.branch = 0
  ) AS e LEFT JOIN (
    SELECT d.branch, d.c0, d.c1, min(depth) AS depth FROM rel_mirror_1_levels AS d GROUP BY d.branch, d.c0, d.c1
  ) AS d ON d.branch = e.pbranch AND d.c0 = e.p0 AND d.c1 = e.p1
)
SELECT steps IS NOT NULL AS value, COALESCE(steps,'[]') AS steps FROM (
  SELECT (
    SELECT steps FROM (
      SELECT winner.v0 AS steps FROM (
        SELECT (
          WITH RECURSIVE rel_mirror_1_trail AS (
            SELECT e.branch, e.c0, e.c1, e.pbranch, e.p0, e.p1, 0 AS pos FROM rel_mirror_1_parents AS e WHERE e.choice = 1 AND e.branch = rel_mirror_1.branch AND e.c0 = rel_mirror_1.c0 AND e.c1 = rel_mirror_1.c1 UNION ALL SELECT e.branch, e.c0, e.c1, e.pbranch, e.p0, e.p1, t.pos + 1 FROM rel_mirror_1_trail AS t JOIN rel_mirror_1_parents AS e ON e.branch = t.pbranch AND e.c0 = t.p0 AND e.c1 = t.p1 WHERE e.choice = 1
          ) SELECT json_group_array(json(step)) FROM (
            SELECT value AS step FROM (
              SELECT t.pos, CASE picked.rule_id WHEN 0 THEN json_array(json_object('predicate','origin','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v0))), json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v1), json_object('kind','identity','entityType','User','id',picked.v2))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 1 THEN json_array(json_object('predicate','mirror','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 2 THEN json_array(json_object('predicate','edge','terms',json_array(json_object('kind','identity','entityType','User','id',picked.v3), json_object('kind','identity','entityType','User','id',picked.v4))), json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) WHEN 3 THEN json_array(json_object('predicate','reach','terms',json_array(json_object('kind','identity','entityType','User','id',picked.c0), json_object('kind','identity','entityType','User','id',picked.c1)))) END AS part FROM rel_mirror_1_trail AS t JOIN rel_mirror_1_parents AS picked ON picked.branch = t.branch AND picked.c0 = t.c0 AND picked.c1 = t.c1 WHERE picked.choice = 1
            ) AS parts CROSS JOIN json_each(part) GROUP BY value ORDER BY min(printf('%010d:%010d',2147483647-pos,key))
          ) AS ordered
        ) AS v0
        FROM rel_mirror_1
        WHERE rel_mirror_1.branch = 0
          AND rel_mirror_1.c0 COLLATE BINARY = ?1
          AND rel_mirror_1.c1 COLLATE BINARY = ?2 LIMIT 1
      ) AS winner
    ) AS paths
  ) AS steps
) AS proof
