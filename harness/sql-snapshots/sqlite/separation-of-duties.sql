-- op: authorize_0 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "pull_requests" AS rel_in_repo_1
  JOIN "repo_members" AS rel_is_member_2 ON rel_is_member_2."repo_id" COLLATE BINARY = rel_in_repo_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3
  WHERE rel_in_repo_1."id" COLLATE BINARY = ?1
    AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    AND rel_is_author_3."id" COLLATE BINARY = ?1
    AND ?2 COLLATE BINARY != rel_is_author_3."author_id"
) AS allowed

-- op: authorize_1 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "pull_requests" AS rel_in_repo_1
  JOIN "repo_members" AS rel_is_member_2 ON rel_is_member_2."repo_id" COLLATE BINARY = rel_in_repo_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3
  WHERE rel_in_repo_1."id" COLLATE BINARY = ?1
    AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    AND rel_is_author_3."id" COLLATE BINARY = ?1
    AND ?2 COLLATE BINARY != rel_is_author_3."author_id"
) AS allowed

-- op: authorize_2 | params: 2
SELECT EXISTS (
  SELECT 1
  FROM "pull_requests" AS rel_in_repo_1
  JOIN "repo_members" AS rel_is_member_2 ON rel_is_member_2."repo_id" COLLATE BINARY = rel_in_repo_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3
  WHERE rel_in_repo_1."id" COLLATE BINARY = ?1
    AND rel_is_member_2."user_id" COLLATE BINARY = ?2
    AND rel_is_author_3."id" COLLATE BINARY = ?1
    AND ?2 COLLATE BINARY != rel_is_author_3."author_id"
) AS allowed

-- op: filter_3 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_repo_2."id" COLLATE BINARY AS v0
  FROM "repo_members" AS rel_is_member_1
  CROSS JOIN "pull_requests" AS rel_in_repo_2 ON rel_in_repo_2."repo_id" COLLATE BINARY = rel_is_member_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3 ON rel_is_author_3."id" COLLATE BINARY = rel_in_repo_2."id"
  WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
    AND ?1 COLLATE BINARY != rel_is_author_3."author_id"
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_4 | params: 1
SELECT rel_in_repo_2."id" COLLATE BINARY AS v0
FROM "repo_members" AS rel_is_member_1
CROSS JOIN "pull_requests" AS rel_in_repo_2 ON rel_in_repo_2."repo_id" COLLATE BINARY = rel_is_member_1."repo_id"
CROSS JOIN "pull_requests" AS rel_is_author_3 ON rel_is_author_3."id" COLLATE BINARY = rel_in_repo_2."id"
WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
  AND ?1 COLLATE BINARY != rel_is_author_3."author_id"

-- op: sql_exists_5 | params: 1
EXISTS (
  SELECT 1
  FROM "pull_requests" AS rel_in_repo_1
  JOIN "repo_members" AS rel_is_member_2 ON rel_is_member_2."repo_id" COLLATE BINARY = rel_in_repo_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3
  WHERE rel_in_repo_1."id" COLLATE BINARY = c.id
    AND rel_is_member_2."user_id" COLLATE BINARY = ?1
    AND rel_is_author_3."id" COLLATE BINARY = c.id
    AND ?1 COLLATE BINARY != rel_is_author_3."author_id"
)

-- op: sql_enumerate_6 | params: 2
SELECT d.v0 FROM (
  SELECT rel_in_repo_2."id" COLLATE BINARY AS v0
  FROM "repo_members" AS rel_is_member_1
  CROSS JOIN "pull_requests" AS rel_in_repo_2 ON rel_in_repo_2."repo_id" COLLATE BINARY = rel_is_member_1."repo_id"
  CROSS JOIN "pull_requests" AS rel_is_author_3 ON rel_is_author_3."id" COLLATE BINARY = rel_in_repo_2."id"
  WHERE rel_is_member_1."user_id" COLLATE BINARY = ?1
    AND ?1 COLLATE BINARY != rel_is_author_3."author_id"
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?2) AS domain WHERE domain.value = d.v0
)
