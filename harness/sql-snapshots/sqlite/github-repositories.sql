-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "repositories" AS rel_repo_visibility_1
      WHERE rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
        AND rel_repo_visibility_1."id" COLLATE BINARY = ?1
    )
    OR (EXISTS (
      SELECT 1
      FROM "repo_roles" AS rel_has_role_2
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?2
        AND rel_has_role_2."repo_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )
    OR EXISTS (
      SELECT 1
      FROM "team_members" AS rel_is_member_3
      JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
      WHERE rel_is_member_3."user_id" COLLATE BINARY = ?2
        AND rel_has_role_4."repo_id" COLLATE BINARY = ?1
        AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )))
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "repositories" AS rel_repo_visibility_1
      WHERE rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
        AND rel_repo_visibility_1."id" COLLATE BINARY = ?1
    )
    OR (EXISTS (
      SELECT 1
      FROM "repo_roles" AS rel_has_role_2
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?2
        AND rel_has_role_2."repo_id" COLLATE BINARY = ?1
        AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )
    OR EXISTS (
      SELECT 1
      FROM "team_members" AS rel_is_member_3
      JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
      WHERE rel_is_member_3."user_id" COLLATE BINARY = ?2
        AND rel_has_role_4."repo_id" COLLATE BINARY = ?1
        AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )))
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "repo_roles" AS rel_has_role_1
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."repo_id" COLLATE BINARY = ?2
        AND rel_has_role_1."role" COLLATE BINARY IN ('write', 'admin')
    )
    OR EXISTS (
      SELECT 1
      FROM "team_members" AS rel_is_member_2
      JOIN "team_repo_roles" AS rel_has_role_3 ON rel_has_role_3."team_id" COLLATE BINARY = rel_is_member_2."team_id"
      WHERE rel_is_member_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_3."repo_id" COLLATE BINARY = ?2
        AND rel_has_role_3."role" COLLATE BINARY IN ('write', 'admin')
    ))
) AS allowed

-- op: authorize_3 | params: 2
SELECT EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "repo_roles" AS rel_has_role_1
      WHERE rel_has_role_1."user_id" COLLATE BINARY = ?1
        AND rel_has_role_1."role" COLLATE BINARY = 'admin'
        AND rel_has_role_1."repo_id" COLLATE BINARY = ?2
    )
    OR EXISTS (
      SELECT 1
      FROM "team_repo_roles" AS rel_has_role_2
      JOIN "team_members" AS rel_is_member_3 ON rel_is_member_3."team_id" COLLATE BINARY = rel_has_role_2."team_id"
      WHERE rel_has_role_2."role" COLLATE BINARY = 'admin'
        AND rel_has_role_2."repo_id" COLLATE BINARY = ?2
        AND rel_is_member_3."user_id" COLLATE BINARY = ?1
    ))
) AS allowed

-- op: filter_4 | params: 2
SELECT d.v0 FROM (
  SELECT rel_repo_visibility_1."id" COLLATE BINARY AS v0
  FROM "repositories" AS rel_repo_visibility_1
  WHERE rel_repo_visibility_1."id" IS NOT NULL
    AND rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
  UNION ALL
  SELECT rel_has_role_2."repo_id" COLLATE BINARY AS v0
  FROM "repo_roles" AS rel_has_role_2
  WHERE rel_has_role_2."repo_id" IS NOT NULL
    AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
  UNION ALL
  SELECT rel_has_role_4."repo_id" COLLATE BINARY AS v0
  FROM "team_members" AS rel_is_member_3
  CROSS JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
  WHERE rel_is_member_3."user_id" COLLATE BINARY = ?1
    AND rel_has_role_4."repo_id" IS NOT NULL
    AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_5 | params: 1
SELECT rel_repo_visibility_1."id" COLLATE BINARY AS v0
FROM "repositories" AS rel_repo_visibility_1
WHERE rel_repo_visibility_1."id" IS NOT NULL
  AND rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
UNION ALL
SELECT rel_has_role_2."repo_id" COLLATE BINARY AS v0
FROM "repo_roles" AS rel_has_role_2
WHERE rel_has_role_2."repo_id" IS NOT NULL
  AND rel_has_role_2."user_id" COLLATE BINARY = ?1
  AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
UNION ALL
SELECT rel_has_role_4."repo_id" COLLATE BINARY AS v0
FROM "team_members" AS rel_is_member_3
CROSS JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
WHERE rel_is_member_3."user_id" COLLATE BINARY = ?1
  AND rel_has_role_4."repo_id" IS NOT NULL
  AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')

-- op: sql_exists_6 | params: 1
EXISTS (
  SELECT 1
  WHERE (EXISTS (
      SELECT 1
      FROM "repositories" AS rel_repo_visibility_1
      WHERE rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
        AND rel_repo_visibility_1."id" COLLATE BINARY = c.id
    )
    OR (EXISTS (
      SELECT 1
      FROM "repo_roles" AS rel_has_role_2
      WHERE rel_has_role_2."user_id" COLLATE BINARY = ?1
        AND rel_has_role_2."repo_id" COLLATE BINARY = c.id
        AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )
    OR EXISTS (
      SELECT 1
      FROM "team_members" AS rel_is_member_3
      JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
      WHERE rel_is_member_3."user_id" COLLATE BINARY = ?1
        AND rel_has_role_4."repo_id" COLLATE BINARY = c.id
        AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')
    )))
)

-- op: sql_enumerate_7 | params: 2
SELECT d.v0 FROM (
  SELECT rel_repo_visibility_1."id" COLLATE BINARY AS v0
  FROM "repositories" AS rel_repo_visibility_1
  WHERE rel_repo_visibility_1."id" IS NOT NULL
    AND rel_repo_visibility_1."visibility" COLLATE BINARY = 'public'
  UNION ALL
  SELECT rel_has_role_2."repo_id" COLLATE BINARY AS v0
  FROM "repo_roles" AS rel_has_role_2
  WHERE rel_has_role_2."repo_id" IS NOT NULL
    AND rel_has_role_2."user_id" COLLATE BINARY = ?1
    AND rel_has_role_2."role" COLLATE BINARY IN ('triage', 'write', 'admin')
  UNION ALL
  SELECT rel_has_role_4."repo_id" COLLATE BINARY AS v0
  FROM "team_members" AS rel_is_member_3
  CROSS JOIN "team_repo_roles" AS rel_has_role_4 ON rel_has_role_4."team_id" COLLATE BINARY = rel_is_member_3."team_id"
  WHERE rel_is_member_3."user_id" COLLATE BINARY = ?1
    AND rel_has_role_4."repo_id" IS NOT NULL
    AND rel_has_role_4."role" COLLATE BINARY IN ('triage', 'write', 'admin')
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
