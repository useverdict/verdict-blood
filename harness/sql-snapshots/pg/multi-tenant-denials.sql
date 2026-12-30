-- op: authorize_0 | params: 5
SELECT EXISTS (
  SELECT 1
  FROM "tenant_roles" AS rel_has_role_1
  JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
  CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_3(c0, c1)
  CROSS JOIN "documents" AS rel_expires_at_4
  WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_in_tenant_2."id" COLLATE "C" = $4::text
    AND rel_has_token_group_3.c0 COLLATE "C" = $3::text
    AND rel_has_token_group_3.c1 COLLATE "C" = 'editors'
    AND rel_expires_at_4."id" COLLATE "C" = $4::text
    AND $5::bigint < rel_expires_at_4."expires_at"
  EXCEPT (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = true
      AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
      AND rel_in_tenant_6."id" COLLATE "C" = $4::text
  )
) AS allowed

-- op: authorize_1 | params: 5
SELECT EXISTS (
  SELECT 1
  FROM "tenant_roles" AS rel_has_role_1
  JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
  CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_3(c0, c1)
  CROSS JOIN "documents" AS rel_expires_at_4
  WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_in_tenant_2."id" COLLATE "C" = $4::text
    AND rel_has_token_group_3.c0 COLLATE "C" = $3::text
    AND rel_has_token_group_3.c1 COLLATE "C" = 'editors'
    AND rel_expires_at_4."id" COLLATE "C" = $4::text
    AND $5::bigint < rel_expires_at_4."expires_at"
  EXCEPT (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = true
      AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
      AND rel_in_tenant_6."id" COLLATE "C" = $4::text
  )
) AS allowed

-- op: authorize_2 | params: 5
SELECT EXISTS (
  SELECT 1
  FROM "tenant_roles" AS rel_has_role_1
  JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
  CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_3(c0, c1)
  CROSS JOIN "documents" AS rel_expires_at_4
  WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_in_tenant_2."id" COLLATE "C" = $4::text
    AND rel_has_token_group_3.c0 COLLATE "C" = $3::text
    AND rel_has_token_group_3.c1 COLLATE "C" = 'editors'
    AND rel_expires_at_4."id" COLLATE "C" = $4::text
    AND $5::bigint < rel_expires_at_4."expires_at"
  EXCEPT (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = true
      AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
      AND rel_in_tenant_6."id" COLLATE "C" = $4::text
  )
) AS allowed

-- op: filter_3 | params: 4
SELECT rel_in_tenant_3."id" COLLATE "C" AS v0
FROM "tenant_roles" AS rel_has_role_1
CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_2(c0, c1)
JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE "C" = rel_in_tenant_3."id"
WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
  AND rel_has_role_1."role" COLLATE "C" = 'editor'
  AND rel_has_token_group_2.c0 COLLATE "C" = $3::text
  AND rel_has_token_group_2.c1 COLLATE "C" = 'editors'
  AND $4::bigint < rel_expires_at_4."expires_at"
EXCEPT (
  SELECT rel_in_tenant_6."id" COLLATE "C" AS v0
  FROM "tenant_members" AS rel_is_suspended_5
  JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
  WHERE rel_is_suspended_5."suspended" = true
    AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
    AND rel_in_tenant_6."id" IS NOT NULL
)

-- op: enumerate_4 | params: 4
SELECT rel_in_tenant_3."id" COLLATE "C" AS v0
FROM "tenant_roles" AS rel_has_role_1
CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_2(c0, c1)
JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE "C" = rel_in_tenant_3."id"
WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
  AND rel_has_role_1."role" COLLATE "C" = 'editor'
  AND rel_has_token_group_2.c0 COLLATE "C" = $3::text
  AND rel_has_token_group_2.c1 COLLATE "C" = 'editors'
  AND $4::bigint < rel_expires_at_4."expires_at"
EXCEPT (
  SELECT rel_in_tenant_6."id" COLLATE "C" AS v0
  FROM "tenant_members" AS rel_is_suspended_5
  JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
  WHERE rel_is_suspended_5."suspended" = true
    AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
    AND rel_in_tenant_6."id" IS NOT NULL
)

-- op: sql_exists_5 | params: 4
EXISTS (
  SELECT 1
  FROM "tenant_roles" AS rel_has_role_1
  JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
  CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_3(c0, c1)
  CROSS JOIN "documents" AS rel_expires_at_4
  WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_in_tenant_2."id" COLLATE "C" = c.id
    AND rel_has_token_group_3.c0 COLLATE "C" = $3::text
    AND rel_has_token_group_3.c1 COLLATE "C" = 'editors'
    AND rel_expires_at_4."id" COLLATE "C" = c.id
    AND $4::bigint < rel_expires_at_4."expires_at"
  EXCEPT (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = true
      AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
      AND rel_in_tenant_6."id" COLLATE "C" = c.id
  )
)

-- op: sql_enumerate_6 | params: 5
SELECT d.v0 FROM (
  SELECT rel_in_tenant_3."id" COLLATE "C" AS v0
  FROM "tenant_roles" AS rel_has_role_1
  CROSS JOIN unnest($1::text[], $2::text[]) AS rel_has_token_group_2(c0, c1)
  JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE "C" = rel_has_role_1."tenant_id"
  JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE "C" = rel_in_tenant_3."id"
  WHERE rel_has_role_1."user_id" COLLATE "C" = $3::text
    AND rel_has_role_1."role" COLLATE "C" = 'editor'
    AND rel_has_token_group_2.c0 COLLATE "C" = $3::text
    AND rel_has_token_group_2.c1 COLLATE "C" = 'editors'
    AND $4::bigint < rel_expires_at_4."expires_at"
  EXCEPT (
    SELECT rel_in_tenant_6."id" COLLATE "C" AS v0
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE "C" = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = true
      AND rel_is_suspended_5."user_id" COLLATE "C" = $3::text
      AND rel_in_tenant_6."id" IS NOT NULL
  )
) AS d WHERE d.v0 = ANY($5::text[])
