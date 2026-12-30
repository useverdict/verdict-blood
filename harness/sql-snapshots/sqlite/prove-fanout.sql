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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text)))) AS premises
  FROM rel_reach_1
  WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_3."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_2."c0"), json_array('edge', 'User', rel_edge_3."c0", 'User', rel_edge_3."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_3."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_2
CROSS JOIN "edge" AS rel_edge_3
WHERE rel_origin_2."c0" COLLATE BINARY = ?1
  AND rel_edge_3."c1" IS NOT NULL
  AND rel_edge_3."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text))), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM rel_reach_1
JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
WHERE rel_reach_1.c0 COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)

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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text)))) AS premises
  FROM rel_reach_1
  WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_3."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_2."c0"), json_array('edge', 'User', rel_edge_3."c0", 'User', rel_edge_3."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_3."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_2
CROSS JOIN "edge" AS rel_edge_3
WHERE rel_origin_2."c0" COLLATE BINARY = ?1
  AND rel_edge_3."c1" IS NOT NULL
  AND rel_edge_3."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text))), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM rel_reach_1
JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
WHERE rel_reach_1.c0 COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)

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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(json_array('share', 'User', rel_share_1."c0", 'User', rel_share_1."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY)) AS premises
  FROM "share" AS rel_share_1
  WHERE rel_share_1."c0" COLLATE BINARY = ?1
    AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
),
proof_candidate_1 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('share', 'User', rel_share_6."c0", 'User', rel_share_6."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY)) AS premises
  FROM rel_reach_2
  JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
    UNION ALL
    SELECT vertex, premises, 1 AS candidate FROM proof_candidate_1
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_3."c0"), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_3
CROSS JOIN "edge" AS rel_edge_4
WHERE rel_origin_3."c0" COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND rel_edge_4."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_5."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('edge', 'User', rel_edge_5."c0", 'User', rel_edge_5."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_5."c1" COLLATE BINARY)) AS premises
FROM rel_reach_2
JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
WHERE rel_reach_2.c0 COLLATE BINARY = ?1
  AND rel_edge_5."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)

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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(json_array('share', 'User', rel_share_1."c0", 'User', rel_share_1."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY)) AS premises
  FROM "share" AS rel_share_1
  WHERE rel_share_1."c0" COLLATE BINARY = ?1
    AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
),
proof_candidate_1 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('share', 'User', rel_share_6."c0", 'User', rel_share_6."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY)) AS premises
  FROM rel_reach_2
  JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
    UNION ALL
    SELECT vertex, premises, 1 AS candidate FROM proof_candidate_1
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_3."c0"), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_3
CROSS JOIN "edge" AS rel_edge_4
WHERE rel_origin_3."c0" COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND rel_edge_4."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_5."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('edge', 'User', rel_edge_5."c0", 'User', rel_edge_5."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_5."c1" COLLATE BINARY)) AS premises
FROM rel_reach_2
JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
WHERE rel_reach_2.c0 COLLATE BINARY = ?1
  AND rel_edge_5."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)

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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(json_array('share', 'User', rel_share_1."c0", 'User', rel_share_1."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY), json_array('allow', 'User', ?1 COLLATE BINARY, 'string', 'read' COLLATE BINARY, 'User', ?2 COLLATE BINARY), json_array('authorize', 'User', ?1, 'string', ?3, 'User', ?2)) AS premises
  FROM "share" AS rel_share_1
  WHERE rel_share_1."c0" COLLATE BINARY = ?1
    AND rel_share_1."c1" COLLATE BINARY = ?2 LIMIT 1
),
proof_candidate_1 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('share', 'User', rel_share_6."c0", 'User', rel_share_6."c1"), json_array('lineage', 'User', ?1 COLLATE BINARY, 'User', ?2 COLLATE BINARY), json_array('allow', 'User', ?1 COLLATE BINARY, 'string', 'read' COLLATE BINARY, 'User', ?2 COLLATE BINARY), json_array('authorize', 'User', ?1, 'string', ?3, 'User', ?2)) AS premises
  FROM rel_reach_2
  JOIN "share" AS rel_share_6 ON rel_share_6."c0" COLLATE BINARY = rel_reach_2.c1
  WHERE rel_share_6."c1" COLLATE BINARY = ?2 LIMIT 1
),
rel_reach_7 AS (
  SELECT ?1 COLLATE BINARY AS c0, ?2 COLLATE BINARY AS c1
  UNION
  SELECT ?1 COLLATE BINARY AS c0, rel_edge_8."c0" COLLATE BINARY AS c1
  FROM rel_reach_7
  JOIN "edge" AS rel_edge_8 ON rel_edge_8."c1" COLLATE BINARY = rel_reach_7.c1
  WHERE rel_reach_7.c0 COLLATE BINARY = ?1
    AND rel_edge_8."c0" IS NOT NULL
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
    UNION ALL
    SELECT vertex, premises, 1 AS candidate FROM proof_candidate_1
  ) AS candidates WHERE NOT EXISTS (
      SELECT 1
      FROM "edge" AS rel_edge_9
      CROSS JOIN "origin" AS rel_origin_10
      JOIN rel_reach_7 ON rel_edge_9."c1" COLLATE BINARY = rel_reach_7.c1
      WHERE rel_edge_9."c0" COLLATE BINARY = ?1
        AND rel_origin_10."c0" COLLATE BINARY = ?1
    )
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_3."c0"), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_3
CROSS JOIN "edge" AS rel_edge_4
WHERE rel_origin_3."c0" COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND rel_edge_4."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)
UNION ALL
SELECT ('rel_reach_2:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_5."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_2:' || json_array(CAST(rel_reach_2.c0 AS text), CAST(rel_reach_2.c1 AS text))), json_array('edge', 'User', rel_edge_5."c0", 'User', rel_edge_5."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_5."c1" COLLATE BINARY)) AS premises
FROM rel_reach_2
JOIN "edge" AS rel_edge_5 ON rel_edge_5."c0" COLLATE BINARY = rel_reach_2.c1
WHERE rel_reach_2.c0 COLLATE BINARY = ?1
  AND rel_edge_5."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (1)
)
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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text)))) AS premises
  FROM rel_reach_1
  WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_3."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_2."c0"), json_array('edge', 'User', rel_edge_3."c0", 'User', rel_edge_3."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_3."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_2
CROSS JOIN "edge" AS rel_edge_3
WHERE rel_origin_2."c0" COLLATE BINARY = ?1
  AND rel_edge_3."c1" IS NOT NULL
  AND rel_edge_3."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text))), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM rel_reach_1
JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
WHERE rel_reach_1.c0 COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
-- op: cycle96 | params: 2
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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text)))) AS premises
  FROM rel_reach_1
  WHERE rel_reach_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_3."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_2."c0"), json_array('edge', 'User', rel_edge_3."c0", 'User', rel_edge_3."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_3."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_2
CROSS JOIN "edge" AS rel_edge_3
WHERE rel_origin_2."c0" COLLATE BINARY = ?1
  AND rel_edge_3."c1" IS NOT NULL
  AND rel_edge_3."c0" COLLATE BINARY = ?1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_reach_1:' || json_array(CAST(?1 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_reach_1:' || json_array(CAST(rel_reach_1.c0 AS text), CAST(rel_reach_1.c1 AS text))), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', ?1 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM rel_reach_1
JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_reach_1.c1
WHERE rel_reach_1.c0 COLLATE BINARY = ?1
  AND rel_edge_4."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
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
proof_candidate_0 AS (
  SELECT NULL AS vertex, json_array(('rel_mirror_1:' || json_array(0, CAST(rel_mirror_1.c0 AS text), CAST(rel_mirror_1.c1 AS text)))) AS premises
  FROM rel_mirror_1
  WHERE rel_mirror_1.branch = 0
    AND rel_mirror_1.c0 COLLATE BINARY = ?1
    AND rel_mirror_1.c1 COLLATE BINARY = ?2 LIMIT 1
),
proof_goals AS MATERIALIZED (
  SELECT vertex, premises, candidate FROM (
    SELECT vertex, premises, 0 AS candidate FROM proof_candidate_0
  ) AS candidates
)
SELECT vertex, premises FROM proof_goals
UNION ALL
SELECT ('rel_mirror_1:' || json_array(1, CAST(rel_origin_2."c0" COLLATE BINARY AS text), CAST(rel_edge_3."c1" COLLATE BINARY AS text))) AS vertex, json_array(json_array('origin', 'User', rel_origin_2."c0"), json_array('edge', 'User', rel_edge_3."c0", 'User', rel_edge_3."c1"), json_array('reach', 'User', rel_origin_2."c0" COLLATE BINARY, 'User', rel_edge_3."c1" COLLATE BINARY)) AS premises
FROM "origin" AS rel_origin_2
JOIN "edge" AS rel_edge_3 ON rel_edge_3."c0" COLLATE BINARY = rel_origin_2."c0"
WHERE rel_edge_3."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_mirror_1:' || json_array(0, CAST(rel_mirror_1.c0 COLLATE BINARY AS text), CAST(rel_mirror_1.c1 COLLATE BINARY AS text))) AS vertex, json_array(('rel_mirror_1:' || json_array(1, CAST(rel_mirror_1.c0 AS text), CAST(rel_mirror_1.c1 AS text))), json_array('mirror', 'User', rel_mirror_1.c0 COLLATE BINARY, 'User', rel_mirror_1.c1 COLLATE BINARY)) AS premises
FROM rel_mirror_1
WHERE rel_mirror_1.branch = 1
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_mirror_1:' || json_array(1, CAST(rel_mirror_1.c0 COLLATE BINARY AS text), CAST(rel_edge_4."c1" COLLATE BINARY AS text))) AS vertex, json_array(('rel_mirror_1:' || json_array(1, CAST(rel_mirror_1.c0 AS text), CAST(rel_mirror_1.c1 AS text))), json_array('edge', 'User', rel_edge_4."c0", 'User', rel_edge_4."c1"), json_array('reach', 'User', rel_mirror_1.c0 COLLATE BINARY, 'User', rel_edge_4."c1" COLLATE BINARY)) AS premises
FROM rel_mirror_1
JOIN "edge" AS rel_edge_4 ON rel_edge_4."c0" COLLATE BINARY = rel_mirror_1.c1
WHERE rel_mirror_1.branch = 1
  AND rel_edge_4."c1" IS NOT NULL
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
UNION ALL
SELECT ('rel_mirror_1:' || json_array(1, CAST(rel_mirror_1.c0 COLLATE BINARY AS text), CAST(rel_mirror_1.c1 COLLATE BINARY AS text))) AS vertex, json_array(('rel_mirror_1:' || json_array(0, CAST(rel_mirror_1.c0 AS text), CAST(rel_mirror_1.c1 AS text))), json_array('reach', 'User', rel_mirror_1.c0 COLLATE BINARY, 'User', rel_mirror_1.c1 COLLATE BINARY)) AS premises
FROM rel_mirror_1
WHERE rel_mirror_1.branch = 0
  AND EXISTS (
  SELECT 1 FROM proof_goals WHERE candidate IN (0)
)
