-- self-join | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  WHERE rel_doc_org_1."c1" IS NOT NULL
    AND rel_doc_org_1."c0" COLLATE "C" = $1::text
)

-- deny | params: 1
SELECT 'a'::text COLLATE "C" AS v0
FROM "admin" AS rel_admin_1
WHERE rel_admin_1."c0" COLLATE "C" = $1::text

-- partial | params: 1
SELECT 'a'::text COLLATE "C" AS v0
FROM "admin" AS rel_admin_1
WHERE rel_admin_1."c0" COLLATE "C" = $1::text
UNION ALL
SELECT 'a'::text COLLATE "C" AS v0
FROM "guest" AS rel_guest_2
WHERE rel_guest_2."c0" COLLATE "C" = $1::text
EXCEPT (
  SELECT 'a'::text COLLATE "C" AS v0
  FROM "contractor" AS rel_contractor_3
  WHERE rel_contractor_3."c0" COLLATE "C" = $1::text
)

-- implication | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "member" AS rel_member_1
  WHERE rel_member_1."c0" COLLATE "C" = $1::text
)

-- present | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  WHERE rel_doc_org_1."c1" IS NOT NULL
    AND rel_doc_org_1."c0" COLLATE "C" = $1::text
)

-- absent | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  JOIN unnest($1::text[]) AS rel_rls_tenant_2(c0) ON rel_rls_tenant_2.c0 COLLATE "C" = rel_doc_org_1."c1"
  WHERE rel_doc_org_1."c0" COLLATE "C" = $2::text
)

-- distinct-elide | params: 0
SELECT rel_document_1."c0" COLLATE "C" AS v0
FROM "document" AS rel_document_1
JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE "C" = rel_document_1."c0"
WHERE rel_link_2."c0" IS NOT NULL

-- duplicate-rows | params: 0
SELECT DISTINCT rel_document_1."c0" COLLATE "C" AS v0
FROM "document" AS rel_document_1
JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE "C" = rel_document_1."c0"
WHERE rel_link_2."c0" IS NOT NULL

-- undetermined-key | params: 0
SELECT DISTINCT rel_document_1."c0" COLLATE "C" AS v0
FROM "document" AS rel_document_1
JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE "C" = rel_document_1."c0"
WHERE rel_link_2."c0" IS NOT NULL
