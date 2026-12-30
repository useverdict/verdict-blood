-- op: authorize_0 | params: 5
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_roles" AS rel_has_role_1
    JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN json_each(?1) AS ctx3_j0
    JOIN json_each(?2) AS ctx3_j1 ON ctx3_j1.key = ctx3_j0.key
    CROSS JOIN "documents" AS rel_expires_at_4
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND rel_in_tenant_2."id" COLLATE BINARY = ?4
      AND ctx3_j0.value COLLATE BINARY = ?3
      AND ctx3_j1.value COLLATE BINARY = 'editors'
      AND rel_expires_at_4."id" COLLATE BINARY = ?4
      AND ?5 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" COLLATE BINARY = ?4
  ) AS denied
) AS allowed

-- op: authorize_1 | params: 5
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_roles" AS rel_has_role_1
    JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN json_each(?1) AS ctx3_j0
    JOIN json_each(?2) AS ctx3_j1 ON ctx3_j1.key = ctx3_j0.key
    CROSS JOIN "documents" AS rel_expires_at_4
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND rel_in_tenant_2."id" COLLATE BINARY = ?4
      AND ctx3_j0.value COLLATE BINARY = ?3
      AND ctx3_j1.value COLLATE BINARY = 'editors'
      AND rel_expires_at_4."id" COLLATE BINARY = ?4
      AND ?5 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" COLLATE BINARY = ?4
  ) AS denied
) AS allowed

-- op: authorize_2 | params: 5
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_roles" AS rel_has_role_1
    JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN json_each(?1) AS ctx3_j0
    JOIN json_each(?2) AS ctx3_j1 ON ctx3_j1.key = ctx3_j0.key
    CROSS JOIN "documents" AS rel_expires_at_4
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND rel_in_tenant_2."id" COLLATE BINARY = ?4
      AND ctx3_j0.value COLLATE BINARY = ?3
      AND ctx3_j1.value COLLATE BINARY = 'editors'
      AND rel_expires_at_4."id" COLLATE BINARY = ?4
      AND ?5 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" COLLATE BINARY = ?4
  ) AS denied
) AS allowed

-- op: filter_3 | params: 5
SELECT d.v0 FROM (
  SELECT v0 FROM (
    SELECT rel_in_tenant_3."id" COLLATE BINARY AS v0
    FROM "tenant_roles" AS rel_has_role_1
    CROSS JOIN json_each(?1) AS ctx2_j0
    JOIN json_each(?2) AS ctx2_j1 ON ctx2_j1.key = ctx2_j0.key
    CROSS JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE BINARY = rel_in_tenant_3."id"
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND ctx2_j0.value COLLATE BINARY = ?3
      AND ctx2_j1.value COLLATE BINARY = 'editors'
      AND ?4 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT v0 FROM (
    SELECT rel_in_tenant_6."id" COLLATE BINARY AS v0
    FROM "tenant_members" AS rel_is_suspended_5
    CROSS JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" IS NOT NULL
  ) AS denied
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?5) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_4 | params: 4
SELECT v0 FROM (
  SELECT rel_in_tenant_3."id" COLLATE BINARY AS v0
  FROM "tenant_roles" AS rel_has_role_1
  CROSS JOIN json_each(?1) AS ctx2_j0
  JOIN json_each(?2) AS ctx2_j1 ON ctx2_j1.key = ctx2_j0.key
  CROSS JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
  CROSS JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE BINARY = rel_in_tenant_3."id"
  WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
    AND rel_has_role_1."role" COLLATE BINARY = 'editor'
    AND ctx2_j0.value COLLATE BINARY = ?3
    AND ctx2_j1.value COLLATE BINARY = 'editors'
    AND ?4 < rel_expires_at_4."expires_at"
) AS granted
EXCEPT
SELECT v0 FROM (
  SELECT rel_in_tenant_6."id" COLLATE BINARY AS v0
  FROM "tenant_members" AS rel_is_suspended_5
  CROSS JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
  WHERE rel_is_suspended_5."suspended" = 1
    AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
    AND rel_in_tenant_6."id" IS NOT NULL
) AS denied

-- op: sql_exists_5 | params: 4
EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_roles" AS rel_has_role_1
    JOIN "documents" AS rel_in_tenant_2 ON rel_in_tenant_2."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN json_each(?1) AS ctx3_j0
    JOIN json_each(?2) AS ctx3_j1 ON ctx3_j1.key = ctx3_j0.key
    CROSS JOIN "documents" AS rel_expires_at_4
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND rel_in_tenant_2."id" COLLATE BINARY = c.id
      AND ctx3_j0.value COLLATE BINARY = ?3
      AND ctx3_j1.value COLLATE BINARY = 'editors'
      AND rel_expires_at_4."id" COLLATE BINARY = c.id
      AND ?4 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "tenant_members" AS rel_is_suspended_5
    JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" COLLATE BINARY = c.id
  ) AS denied
)

-- op: sql_enumerate_6 | params: 5
SELECT d.v0 FROM (
  SELECT v0 FROM (
    SELECT rel_in_tenant_3."id" COLLATE BINARY AS v0
    FROM "tenant_roles" AS rel_has_role_1
    CROSS JOIN json_each(?1) AS ctx2_j0
    JOIN json_each(?2) AS ctx2_j1 ON ctx2_j1.key = ctx2_j0.key
    CROSS JOIN "documents" AS rel_in_tenant_3 ON rel_in_tenant_3."tenant_id" COLLATE BINARY = rel_has_role_1."tenant_id"
    CROSS JOIN "documents" AS rel_expires_at_4 ON rel_expires_at_4."id" COLLATE BINARY = rel_in_tenant_3."id"
    WHERE rel_has_role_1."user_id" COLLATE BINARY = ?3
      AND rel_has_role_1."role" COLLATE BINARY = 'editor'
      AND ctx2_j0.value COLLATE BINARY = ?3
      AND ctx2_j1.value COLLATE BINARY = 'editors'
      AND ?4 < rel_expires_at_4."expires_at"
  ) AS granted
  EXCEPT
  SELECT v0 FROM (
    SELECT rel_in_tenant_6."id" COLLATE BINARY AS v0
    FROM "tenant_members" AS rel_is_suspended_5
    CROSS JOIN "documents" AS rel_in_tenant_6 ON rel_in_tenant_6."tenant_id" COLLATE BINARY = rel_is_suspended_5."tenant_id"
    WHERE rel_is_suspended_5."suspended" = 1
      AND rel_is_suspended_5."user_id" COLLATE BINARY = ?3
      AND rel_in_tenant_6."id" IS NOT NULL
  ) AS denied
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?5) AS domain WHERE domain.value = d.v0
)
