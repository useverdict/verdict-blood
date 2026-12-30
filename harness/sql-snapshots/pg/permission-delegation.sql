-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "household_members" AS rel_household_member_1
      JOIN "meetings" AS rel_meeting_2 ON rel_meeting_2."household_id" COLLATE "C" = rel_household_member_1."household_id"
      JOIN "tasks" AS rel_task_3 ON rel_task_3."meeting_id" COLLATE "C" = rel_meeting_2."meeting_id"
      WHERE rel_household_member_1."member_id" COLLATE "C" = $1::text
        AND rel_task_3."task_id" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "household_members" AS rel_household_member_1
      JOIN "meetings" AS rel_meeting_2 ON rel_meeting_2."household_id" COLLATE "C" = rel_household_member_1."household_id"
      JOIN "tasks" AS rel_task_3 ON rel_task_3."meeting_id" COLLATE "C" = rel_meeting_2."meeting_id"
      WHERE rel_household_member_1."member_id" COLLATE "C" = $1::text
        AND rel_task_3."task_id" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "folder_admins" AS rel_folder_admin_1
      WHERE rel_folder_admin_1."actor" COLLATE "C" = $1::text
        AND rel_folder_admin_1."folder" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM "folder_admins" AS rel_folder_admin_1
      WHERE rel_folder_admin_1."actor" COLLATE "C" = $1::text
        AND rel_folder_admin_1."folder" COLLATE "C" = $2::text
    )
) AS allowed

-- op: authorize_4 | params: 3
SELECT EXISTS (
  WITH RECURSIVE rel_has_permission_1 AS (
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_folder_grant_2."folder" COLLATE "C" AS c2
    FROM "folder_grants" AS rel_folder_grant_2
    WHERE rel_folder_grant_2."folder" IS NOT NULL
      AND rel_folder_grant_2."actor" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_parent_3."child" COLLATE "C" AS c2
    FROM rel_has_permission_1
    JOIN "folder_parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_permission_1.c2
    WHERE rel_has_permission_1.c0 COLLATE "C" = $1::text
      AND rel_has_permission_1.c1 COLLATE "C" = 'read'
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_permission_1
      WHERE rel_has_permission_1.c1 COLLATE "C" = $2::text
        AND rel_has_permission_1.c2 COLLATE "C" = $3::text
    )
) AS allowed

-- op: filter_5 | params: 2
WITH RECURSIVE rel_has_permission_1 AS (
  SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_folder_grant_2."folder" COLLATE "C" AS c2
  FROM "folder_grants" AS rel_folder_grant_2
  WHERE rel_folder_grant_2."folder" IS NOT NULL
    AND rel_folder_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_parent_3."child" COLLATE "C" AS c2
  FROM rel_has_permission_1
  JOIN "folder_parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_permission_1.c2
  WHERE rel_has_permission_1.c0 COLLATE "C" = $1::text
    AND rel_has_permission_1.c1 COLLATE "C" = 'read'
    AND rel_parent_3."child" IS NOT NULL
)
SELECT rel_has_permission_1.c2 COLLATE "C" AS v0
FROM rel_has_permission_1
WHERE rel_has_permission_1.c1 COLLATE "C" = $2::text

-- op: enumerate_6 | params: 2
WITH RECURSIVE rel_has_permission_1 AS (
  SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_folder_grant_2."folder" COLLATE "C" AS c2
  FROM "folder_grants" AS rel_folder_grant_2
  WHERE rel_folder_grant_2."folder" IS NOT NULL
    AND rel_folder_grant_2."actor" COLLATE "C" = $1::text
  UNION
  SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_parent_3."child" COLLATE "C" AS c2
  FROM rel_has_permission_1
  JOIN "folder_parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_permission_1.c2
  WHERE rel_has_permission_1.c0 COLLATE "C" = $1::text
    AND rel_has_permission_1.c1 COLLATE "C" = 'read'
    AND rel_parent_3."child" IS NOT NULL
)
SELECT rel_has_permission_1.c2 COLLATE "C" AS v0
FROM rel_has_permission_1
WHERE rel_has_permission_1.c1 COLLATE "C" = $2::text

-- op: sql_exists_7 | params: 2
EXISTS (
  WITH RECURSIVE rel_has_permission_1 AS (
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_folder_grant_2."folder" COLLATE "C" AS c2
    FROM "folder_grants" AS rel_folder_grant_2
    WHERE rel_folder_grant_2."folder" IS NOT NULL
      AND rel_folder_grant_2."actor" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_parent_3."child" COLLATE "C" AS c2
    FROM rel_has_permission_1
    JOIN "folder_parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_permission_1.c2
    WHERE rel_has_permission_1.c0 COLLATE "C" = $1::text
      AND rel_has_permission_1.c1 COLLATE "C" = 'read'
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT 1
  WHERE EXISTS (
      SELECT 1
      FROM rel_has_permission_1
      WHERE rel_has_permission_1.c1 COLLATE "C" = $2::text
        AND rel_has_permission_1.c2 COLLATE "C" = c.id
    )
)

-- op: sql_enumerate_8 | params: 3
SELECT d.v0 FROM (
  WITH RECURSIVE rel_has_permission_1 AS (
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_folder_grant_2."folder" COLLATE "C" AS c2
    FROM "folder_grants" AS rel_folder_grant_2
    WHERE rel_folder_grant_2."folder" IS NOT NULL
      AND rel_folder_grant_2."actor" COLLATE "C" = $1::text
    UNION
    SELECT $1::text COLLATE "C" AS c0, 'read'::text COLLATE "C" AS c1, rel_parent_3."child" COLLATE "C" AS c2
    FROM rel_has_permission_1
    JOIN "folder_parents" AS rel_parent_3 ON rel_parent_3."parent" COLLATE "C" = rel_has_permission_1.c2
    WHERE rel_has_permission_1.c0 COLLATE "C" = $1::text
      AND rel_has_permission_1.c1 COLLATE "C" = 'read'
      AND rel_parent_3."child" IS NOT NULL
  )
  SELECT rel_has_permission_1.c2 COLLATE "C" AS v0
  FROM rel_has_permission_1
  WHERE rel_has_permission_1.c1 COLLATE "C" = $2::text
) AS d WHERE d.v0 = ANY($3::text[])

-- op: query_9 | params: 1
SELECT DISTINCT rel_parent_1."parent" COLLATE "C" AS v0
FROM "folder_parents" AS rel_parent_1
WHERE rel_parent_1."parent" IS NOT NULL
  AND rel_parent_1."child" COLLATE "C" = $1::text
