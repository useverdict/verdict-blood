-- op: authorize_0 | params: 3
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "items" AS rel_belongs_to_1
    CROSS JOIN "active_users" AS rel_is_active_2
    WHERE rel_belongs_to_1."id" COLLATE BINARY = ?1
      AND rel_belongs_to_1."organization_id" COLLATE BINARY = ?2
      AND rel_is_active_2."user_id" COLLATE BINARY = ?3
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?3
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?3
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = ?1
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = ?1
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = ?1
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
          ))))
      ))
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "suspended_users" AS rel_is_suspended_36
    WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?3
  ) AS denied
) AS allowed

-- op: authorize_1 | params: 3
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "items" AS rel_belongs_to_13
    CROSS JOIN "active_users" AS rel_is_active_14
    WHERE rel_belongs_to_13."id" COLLATE BINARY = ?1
      AND rel_belongs_to_13."organization_id" COLLATE BINARY = ?2
      AND rel_is_active_14."user_id" COLLATE BINARY = ?3
      AND EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_1
        WHERE rel_is_within_1."ancestor_id" IS NOT NULL
          AND rel_is_within_1."descendant_id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_2
            WHERE rel_user_share_2."user_id" COLLATE BINARY = ?3
              AND rel_user_share_2."role" COLLATE BINARY = 'editor'
              AND rel_user_share_2."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_3
            JOIN "team_roles" AS rel_has_team_role_4 ON rel_has_team_role_4."team_id" COLLATE BINARY = rel_shared_with_team_3."team_id"
            WHERE rel_shared_with_team_3."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
              AND rel_shared_with_team_3."role" COLLATE BINARY = 'editor'
              AND rel_has_team_role_4."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_4."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_5
            CROSS JOIN "group_profiles" AS rel_group_profile_6 ON rel_group_profile_6."group_id" COLLATE BINARY = rel_shared_with_group_5."group_id"
            JOIN "linked_profiles" AS rel_linked_profile_7 ON rel_linked_profile_7."profile_id" COLLATE BINARY = rel_group_profile_6."profile_id"
            WHERE rel_shared_with_group_5."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
              AND rel_shared_with_group_5."role" COLLATE BINARY = 'editor'
              AND rel_linked_profile_7."user_id" COLLATE BINARY = ?3
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_8
            JOIN "team_roles" AS rel_has_team_role_9 ON rel_has_team_role_9."team_id" COLLATE BINARY = rel_team_root_folder_8."team_id"
            WHERE rel_team_root_folder_8."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
              AND rel_has_team_role_9."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_9."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_10
            WHERE rel_personal_root_folder_10."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
              AND rel_personal_root_folder_10."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_12
            WHERE rel_has_org_role_12."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_12."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_12."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_11
            WHERE rel_module_root_folder_11."item_id" COLLATE BINARY = rel_is_within_1."ancestor_id"
              AND rel_module_root_folder_11."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_11."organization_id" COLLATE BINARY = ?2
          ))))
      )
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "suspended_users" AS rel_is_suspended_15
    WHERE rel_is_suspended_15."user_id" COLLATE BINARY = ?3
  ) AS denied
) AS allowed

-- op: authorize_2 | params: 3
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "items" AS rel_belongs_to_1
    CROSS JOIN "active_users" AS rel_is_active_2
    WHERE rel_belongs_to_1."id" COLLATE BINARY = ?1
      AND rel_belongs_to_1."organization_id" COLLATE BINARY = ?2
      AND rel_is_active_2."user_id" COLLATE BINARY = ?3
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?3
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?3
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = ?1
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = ?1
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = ?1
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
          ))))
      ))
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "suspended_users" AS rel_is_suspended_36
    WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?3
  ) AS denied
) AS allowed

-- op: authorize_3 | params: 3
SELECT EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "items" AS rel_belongs_to_1
    CROSS JOIN "active_users" AS rel_is_active_2
    WHERE rel_belongs_to_1."id" COLLATE BINARY = ?1
      AND rel_belongs_to_1."organization_id" COLLATE BINARY = ?2
      AND rel_is_active_2."user_id" COLLATE BINARY = ?3
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?3
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?3
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = ?1
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = ?1
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?3
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = ?1
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?3
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = ?1
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?3
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
          ))))
      ))
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "suspended_users" AS rel_is_suspended_36
    WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?3
  ) AS denied
) AS allowed

-- op: filter_4 | params: 3
SELECT d.v0 FROM (
  SELECT permitted.v0 FROM (
    SELECT rel_belongs_to_2."id" COLLATE BINARY AS v0
    FROM "active_users" AS rel_is_active_1
    CROSS JOIN "items" AS rel_belongs_to_2
    WHERE rel_is_active_1."user_id" COLLATE BINARY = ?1
      AND rel_belongs_to_2."id" IS NOT NULL
      AND rel_belongs_to_2."organization_id" COLLATE BINARY = ?2
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = rel_belongs_to_2."id"
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?1
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?1
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?1
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = rel_belongs_to_2."id"
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?1
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
          ))))
      ))
  ) AS permitted WHERE NOT EXISTS (
      SELECT 1 FROM (
        SELECT NULL COLLATE BINARY AS v0
        FROM "suspended_users" AS rel_is_suspended_36
        WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?1
      ) AS blocked WHERE blocked.v0 IS NULL OR blocked.v0 = permitted.v0
    )
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?3) AS domain WHERE domain.value = d.v0
)

-- op: enumerate_5 | params: 2
SELECT permitted.v0 FROM (
  SELECT rel_belongs_to_2."id" COLLATE BINARY AS v0
  FROM "active_users" AS rel_is_active_1
  CROSS JOIN "items" AS rel_belongs_to_2
  WHERE rel_is_active_1."user_id" COLLATE BINARY = ?1
    AND rel_belongs_to_2."id" IS NOT NULL
    AND rel_belongs_to_2."organization_id" COLLATE BINARY = ?2
    AND (EXISTS (
      SELECT 1
      FROM "item_lineage" AS rel_is_within_3
      WHERE rel_is_within_3."ancestor_id" IS NOT NULL
        AND rel_is_within_3."descendant_id" COLLATE BINARY = rel_belongs_to_2."id"
        AND (EXISTS (
          SELECT 1
          FROM "item_shares" AS rel_user_share_4
          WHERE rel_user_share_4."user_id" COLLATE BINARY = ?1
            AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
        )
        OR EXISTS (
          SELECT 1
          FROM "team_shares" AS rel_shared_with_team_5
          JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
          WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_has_team_role_6."user_id" COLLATE BINARY = ?1
            AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
            AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
        )
        OR EXISTS (
          SELECT 1
          FROM "group_shares" AS rel_shared_with_group_7
          CROSS JOIN "linked_profiles" AS rel_linked_profile_8
          CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
          WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_linked_profile_8."user_id" COLLATE BINARY = ?1
            AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
        )
        OR EXISTS (
          SELECT 1
          FROM "team_root_folders" AS rel_team_root_folder_10
          JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
          WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_has_team_role_11."user_id" COLLATE BINARY = ?1
            AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
        )
        OR EXISTS (
          SELECT 1
          FROM "personal_root_folders" AS rel_personal_root_folder_14
          WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?1
        )
        OR (EXISTS (
          SELECT 1
          FROM "organization_roles" AS rel_has_org_role_17
          WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
            AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
            AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
        ) AND (EXISTS (
          SELECT 1
          FROM "module_root_folders" AS rel_module_root_folder_16
          WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
            AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
        )
        OR EXISTS (
          SELECT 1
          FROM "module_root_folders" AS rel_module_root_folder_18
          WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
            AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
            AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
        ))))
    )
    OR EXISTS (
      SELECT 1
      FROM "items" AS rel_is_folder_23
      WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
        AND rel_is_folder_23."id" COLLATE BINARY = rel_belongs_to_2."id"
        AND (EXISTS (
          SELECT 1
          FROM "team_root_folders" AS rel_team_root_folder_30
          JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
          WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = rel_belongs_to_2."id"
            AND rel_has_team_role_31."user_id" COLLATE BINARY = ?1
            AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
        )
        OR EXISTS (
          SELECT 1
          FROM "archive_root_folders" AS rel_archive_root_folder_32
          WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = rel_belongs_to_2."id"
            AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?1
        )
        OR (EXISTS (
          SELECT 1
          FROM "organization_roles" AS rel_has_org_role_17
          WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
            AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
            AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
        ) AND (EXISTS (
          SELECT 1
          FROM "module_root_folders" AS rel_module_root_folder_33
          WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = rel_belongs_to_2."id"
            AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
            AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
        )
        OR EXISTS (
          SELECT 1
          FROM "organization_system_folders" AS rel_org_system_folder_35
          WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = rel_belongs_to_2."id"
            AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
        )))
        OR (EXISTS (
          SELECT 1
          FROM "organization_roles" AS rel_has_org_role_21
          WHERE rel_has_org_role_21."role" IS NOT NULL
            AND rel_has_org_role_21."user_id" COLLATE BINARY = ?1
            AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
        ) AND (EXISTS (
          SELECT 1
          FROM "module_root_folders" AS rel_module_root_folder_34
          WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = rel_belongs_to_2."id"
            AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
            AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
        ))))
    ))
) AS permitted WHERE NOT EXISTS (
  SELECT 1 FROM (
    SELECT NULL COLLATE BINARY AS v0
    FROM "suspended_users" AS rel_is_suspended_36
    WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?1
  ) AS blocked WHERE blocked.v0 IS NULL OR blocked.v0 = permitted.v0
)

-- op: sql_exists_6 | params: 2
EXISTS (
  SELECT 1 FROM (
    SELECT 1
    FROM "items" AS rel_belongs_to_1
    CROSS JOIN "active_users" AS rel_is_active_2
    WHERE rel_belongs_to_1."id" COLLATE BINARY = c.id
      AND rel_belongs_to_1."organization_id" COLLATE BINARY = ?1
      AND rel_is_active_2."user_id" COLLATE BINARY = ?2
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = c.id
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?2
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?2
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?2
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?2
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?2
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?1
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?1
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = c.id
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = c.id
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?2
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = c.id
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?2
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = c.id
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?1
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = c.id
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?1
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?2
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?1
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = c.id
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?1
          ))))
      ))
  ) AS granted
  EXCEPT
  SELECT 1 FROM (
    SELECT 1
    FROM "suspended_users" AS rel_is_suspended_36
    WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?2
  ) AS denied
)

-- op: sql_enumerate_7 | params: 3
SELECT d.v0 FROM (
  SELECT permitted.v0 FROM (
    SELECT rel_belongs_to_2."id" COLLATE BINARY AS v0
    FROM "active_users" AS rel_is_active_1
    CROSS JOIN "items" AS rel_belongs_to_2
    WHERE rel_is_active_1."user_id" COLLATE BINARY = ?1
      AND rel_belongs_to_2."id" IS NOT NULL
      AND rel_belongs_to_2."organization_id" COLLATE BINARY = ?2
      AND (EXISTS (
        SELECT 1
        FROM "item_lineage" AS rel_is_within_3
        WHERE rel_is_within_3."ancestor_id" IS NOT NULL
          AND rel_is_within_3."descendant_id" COLLATE BINARY = rel_belongs_to_2."id"
          AND (EXISTS (
            SELECT 1
            FROM "item_shares" AS rel_user_share_4
            WHERE rel_user_share_4."user_id" COLLATE BINARY = ?1
              AND rel_user_share_4."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_user_share_4."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_shares" AS rel_shared_with_team_5
            JOIN "team_roles" AS rel_has_team_role_6 ON rel_has_team_role_6."team_id" COLLATE BINARY = rel_shared_with_team_5."team_id"
            WHERE rel_shared_with_team_5."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_6."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_6."role" COLLATE BINARY IN ('member', 'lead')
              AND rel_shared_with_team_5."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "group_shares" AS rel_shared_with_group_7
            CROSS JOIN "linked_profiles" AS rel_linked_profile_8
            CROSS JOIN "group_profiles" AS rel_group_profile_9 ON rel_group_profile_9."profile_id" COLLATE BINARY = rel_linked_profile_8."profile_id" AND rel_group_profile_9."group_id" COLLATE BINARY = rel_shared_with_group_7."group_id"
            WHERE rel_shared_with_group_7."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_linked_profile_8."user_id" COLLATE BINARY = ?1
              AND rel_shared_with_group_7."role" COLLATE BINARY IN ('viewer', 'editor')
          )
          OR EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_10
            JOIN "team_roles" AS rel_has_team_role_11 ON rel_has_team_role_11."team_id" COLLATE BINARY = rel_team_root_folder_10."team_id"
            WHERE rel_team_root_folder_10."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_has_team_role_11."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_11."role" COLLATE BINARY IN ('lead', 'owner')
          )
          OR EXISTS (
            SELECT 1
            FROM "personal_root_folders" AS rel_personal_root_folder_14
            WHERE rel_personal_root_folder_14."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_personal_root_folder_14."user_id" COLLATE BINARY = ?1
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_16
            WHERE rel_module_root_folder_16."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_16."module" COLLATE BINARY = 'org_files'
              AND rel_module_root_folder_16."organization_id" COLLATE BINARY = ?2
          )
          OR EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_18
            WHERE rel_module_root_folder_18."item_id" COLLATE BINARY = rel_is_within_3."ancestor_id"
              AND rel_module_root_folder_18."module" COLLATE BINARY = 'shared_templates'
              AND rel_module_root_folder_18."organization_id" COLLATE BINARY = ?2
          ))))
      )
      OR EXISTS (
        SELECT 1
        FROM "items" AS rel_is_folder_23
        WHERE rel_is_folder_23."kind" COLLATE BINARY = 'folder'
          AND rel_is_folder_23."id" COLLATE BINARY = rel_belongs_to_2."id"
          AND (EXISTS (
            SELECT 1
            FROM "team_root_folders" AS rel_team_root_folder_30
            JOIN "team_roles" AS rel_has_team_role_31 ON rel_has_team_role_31."team_id" COLLATE BINARY = rel_team_root_folder_30."team_id"
            WHERE rel_team_root_folder_30."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_has_team_role_31."user_id" COLLATE BINARY = ?1
              AND rel_has_team_role_31."role" COLLATE BINARY IN ('member', 'lead')
          )
          OR EXISTS (
            SELECT 1
            FROM "archive_root_folders" AS rel_archive_root_folder_32
            WHERE rel_archive_root_folder_32."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_archive_root_folder_32."user_id" COLLATE BINARY = ?1
          )
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_17
            WHERE rel_has_org_role_17."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_17."organization_id" COLLATE BINARY = ?2
              AND rel_has_org_role_17."role" COLLATE BINARY IN ('staff', 'admin')
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_33
            WHERE rel_module_root_folder_33."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_module_root_folder_33."organization_id" COLLATE BINARY = ?2
              AND rel_module_root_folder_33."module" COLLATE BINARY IN ('projects', 'notes', 'archives')
          )
          OR EXISTS (
            SELECT 1
            FROM "organization_system_folders" AS rel_org_system_folder_35
            WHERE rel_org_system_folder_35."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_org_system_folder_35."organization_id" COLLATE BINARY = ?2
          )))
          OR (EXISTS (
            SELECT 1
            FROM "organization_roles" AS rel_has_org_role_21
            WHERE rel_has_org_role_21."role" IS NOT NULL
              AND rel_has_org_role_21."user_id" COLLATE BINARY = ?1
              AND rel_has_org_role_21."organization_id" COLLATE BINARY = ?2
          ) AND (EXISTS (
            SELECT 1
            FROM "module_root_folders" AS rel_module_root_folder_34
            WHERE rel_module_root_folder_34."item_id" COLLATE BINARY = rel_belongs_to_2."id"
              AND rel_module_root_folder_34."module" COLLATE BINARY = 'workspaces'
              AND rel_module_root_folder_34."organization_id" COLLATE BINARY = ?2
          ))))
      ))
  ) AS permitted WHERE NOT EXISTS (
      SELECT 1 FROM (
        SELECT NULL COLLATE BINARY AS v0
        FROM "suspended_users" AS rel_is_suspended_36
        WHERE rel_is_suspended_36."user_id" COLLATE BINARY = ?1
      ) AS blocked WHERE blocked.v0 IS NULL OR blocked.v0 = permitted.v0
    )
) AS d WHERE EXISTS (
  SELECT 1 FROM json_each(?3) AS domain WHERE domain.value = d.v0
)

-- op: query_8 | params: 1
SELECT 1 AS v0
FROM "items" AS rel_is_folder_1
CROSS JOIN "items" AS rel_item_record_2
WHERE rel_is_folder_1."kind" COLLATE BINARY = 'folder'
  AND rel_is_folder_1."id" COLLATE BINARY = ?1
  AND rel_item_record_2."id" COLLATE BINARY = ?1

-- op: query_9 | params: 1
SELECT 1 AS v0
FROM "item_shares" AS rel_has_viewer_1
CROSS JOIN "item_shares" AS rel_has_editor_2
WHERE rel_has_viewer_1."role" COLLATE BINARY = 'viewer'
  AND rel_has_viewer_1."item_id" COLLATE BINARY = ?1
  AND rel_has_editor_2."role" COLLATE BINARY = 'editor'
  AND rel_has_editor_2."item_id" COLLATE BINARY = ?1
