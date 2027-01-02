-- self-join | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  WHERE rel_doc_org_1."c1" IS NOT NULL
    AND rel_doc_org_1."c0" COLLATE BINARY = ?1
)

-- deny | params: 1
SELECT 'a' COLLATE BINARY AS v0
FROM "admin" AS rel_admin_1
WHERE rel_admin_1."c0" COLLATE BINARY = ?1

-- partial | params: 1
SELECT v0 FROM (
  SELECT 'a' COLLATE BINARY AS v0
  FROM "admin" AS rel_admin_1
  WHERE rel_admin_1."c0" COLLATE BINARY = ?1
  UNION ALL
  SELECT 'a' COLLATE BINARY AS v0
  FROM "guest" AS rel_guest_2
  WHERE rel_guest_2."c0" COLLATE BINARY = ?1
) AS granted
EXCEPT
SELECT v0 FROM (
  SELECT 'a' COLLATE BINARY AS v0
  FROM "contractor" AS rel_contractor_3
  WHERE rel_contractor_3."c0" COLLATE BINARY = ?1
) AS denied

-- implication | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "member" AS rel_member_1
  WHERE rel_member_1."c0" COLLATE BINARY = ?1
)

-- present | params: 1
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  WHERE rel_doc_org_1."c1" IS NOT NULL
    AND rel_doc_org_1."c0" COLLATE BINARY = ?1
)

-- absent | params: 2
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "doc_org" AS rel_doc_org_1
  JOIN json_each(?1) AS ctx2_j0 ON ctx2_j0.value COLLATE BINARY = rel_doc_org_1."c1"
  WHERE rel_doc_org_1."c0" COLLATE BINARY = ?2
)

-- distinct-elide | params: 0
SELECT rel_document_1."c0" COLLATE BINARY AS v0
FROM "document" AS rel_document_1
CROSS JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE BINARY = rel_document_1."c0"
WHERE rel_document_1."c0" COLLATE BINARY >= ''
  AND rel_link_2."c0" IS NOT NULL

-- duplicate-rows | params: 0
SELECT DISTINCT rel_document_1."c0" COLLATE BINARY AS v0
FROM "document" AS rel_document_1
CROSS JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE BINARY = rel_document_1."c0"
WHERE rel_document_1."c0" COLLATE BINARY >= ''
  AND rel_link_2."c0" IS NOT NULL

-- undetermined-key | params: 0
SELECT DISTINCT rel_document_1."c0" COLLATE BINARY AS v0
FROM "document" AS rel_document_1
CROSS JOIN "link" AS rel_link_2 ON rel_link_2."c1" COLLATE BINARY = rel_document_1."c0"
WHERE rel_document_1."c0" COLLATE BINARY >= ''
  AND rel_link_2."c0" IS NOT NULL
