-- op: query_0 | params: 1
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_task_1
  WHERE rel_is_task_1."id" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_2
      WHERE rel_is_completed_2."completed" = 1
        AND rel_is_completed_2."id" COLLATE BINARY = ?1
    )
    AND NOT EXISTS (
      SELECT 1
      FROM rel_requires_task_3
      WHERE rel_requires_task_3.c0 COLLATE BINARY = ?1
        AND NOT EXISTS (
          SELECT 1
          FROM "tasks" AS rel_is_completed_6
          WHERE rel_is_completed_6."completed" = 1
            AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
        )
    )
)

-- op: query_1 | params: 1
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_task_1
  WHERE rel_is_task_1."id" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_2
      WHERE rel_is_completed_2."completed" = 1
        AND rel_is_completed_2."id" COLLATE BINARY = ?1
    )
    AND NOT EXISTS (
      SELECT 1
      FROM rel_requires_task_3
      WHERE rel_requires_task_3.c0 COLLATE BINARY = ?1
        AND NOT EXISTS (
          SELECT 1
          FROM "tasks" AS rel_is_completed_6
          WHERE rel_is_completed_6."completed" = 1
            AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
        )
    )
)

-- op: query_2 | params: 1
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_task_1
  WHERE rel_is_task_1."id" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_2
      WHERE rel_is_completed_2."completed" = 1
        AND rel_is_completed_2."id" COLLATE BINARY = ?1
    )
    AND NOT EXISTS (
      SELECT 1
      FROM rel_requires_task_3
      WHERE rel_requires_task_3.c0 COLLATE BINARY = ?1
        AND NOT EXISTS (
          SELECT 1
          FROM "tasks" AS rel_is_completed_6
          WHERE rel_is_completed_6."completed" = 1
            AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
        )
    )
)

-- op: query_3 | params: 1
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_task_1
  WHERE rel_is_task_1."id" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_2
      WHERE rel_is_completed_2."completed" = 1
        AND rel_is_completed_2."id" COLLATE BINARY = ?1
    )
    AND NOT EXISTS (
      SELECT 1
      FROM rel_requires_task_3
      WHERE rel_requires_task_3.c0 COLLATE BINARY = ?1
        AND NOT EXISTS (
          SELECT 1
          FROM "tasks" AS rel_is_completed_6
          WHERE rel_is_completed_6."completed" = 1
            AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
        )
    )
)

-- op: query_4 | params: 1
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_task_1
  WHERE rel_is_task_1."id" COLLATE BINARY = ?1
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_2
      WHERE rel_is_completed_2."completed" = 1
        AND rel_is_completed_2."id" COLLATE BINARY = ?1
    )
    AND NOT EXISTS (
      SELECT 1
      FROM rel_requires_task_3
      WHERE rel_requires_task_3.c0 COLLATE BINARY = ?1
        AND NOT EXISTS (
          SELECT 1
          FROM "tasks" AS rel_is_completed_6
          WHERE rel_is_completed_6."completed" = 1
            AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
        )
    )
)

-- op: query_5 | params: 0
WITH RECURSIVE rel_requires_task_3 AS (
  SELECT rel_blocked_by_4."task_id" COLLATE BINARY AS c0, rel_blocked_by_4."prerequisite_id" COLLATE BINARY AS c1
  FROM "task_blockers" AS rel_blocked_by_4
  WHERE rel_blocked_by_4."task_id" IS NOT NULL
    AND rel_blocked_by_4."prerequisite_id" COLLATE BINARY >= ''
  UNION
  SELECT rel_blocked_by_5."task_id" COLLATE BINARY AS c0, rel_requires_task_3.c1 COLLATE BINARY AS c1
  FROM rel_requires_task_3
  CROSS JOIN "task_blockers" AS rel_blocked_by_5 ON rel_blocked_by_5."prerequisite_id" COLLATE BINARY = rel_requires_task_3.c0
  WHERE rel_blocked_by_5."task_id" IS NOT NULL
)
SELECT DISTINCT rel_is_task_1."id" COLLATE BINARY AS v0
FROM "tasks" AS rel_is_task_1
WHERE rel_is_task_1."id" COLLATE BINARY >= ''
  AND NOT EXISTS (
  SELECT 1
  FROM "tasks" AS rel_is_completed_2
  WHERE rel_is_completed_2."completed" = 1
    AND rel_is_completed_2."id" COLLATE BINARY = rel_is_task_1."id"
)
  AND NOT EXISTS (
  SELECT 1
  FROM rel_requires_task_3
  WHERE rel_requires_task_3.c0 COLLATE BINARY = rel_is_task_1."id"
    AND NOT EXISTS (
      SELECT 1
      FROM "tasks" AS rel_is_completed_6
      WHERE rel_is_completed_6."completed" = 1
        AND rel_is_completed_6."id" COLLATE BINARY = rel_requires_task_3.c1
    )
)
