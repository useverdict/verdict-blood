-- op: query_0 | params: 2
SELECT DISTINCT rel_invoice_status_2."amount" AS v0
FROM "approvers" AS rel_approver_1
CROSS JOIN "invoice_status" AS rel_invoice_status_2
WHERE rel_approver_1."user_id" COLLATE BINARY = ?1
  AND rel_approver_1."invoice_id" COLLATE BINARY = ?2
  AND rel_invoice_status_2."amount" IS NOT NULL
  AND rel_invoice_status_2."invoice_id" COLLATE BINARY = ?2
  AND rel_invoice_status_2."open" = 1

-- op: query_1 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "invoice_status" AS rel_invoice_status_1
  CROSS JOIN "approvers" AS rel_approver_2
  WHERE rel_invoice_status_1."invoice_id" COLLATE BINARY = ?1
    AND rel_invoice_status_1."amount" = ?2
    AND rel_invoice_status_1."open" = 1
    AND rel_approver_2."user_id" COLLATE BINARY = ?3
    AND rel_approver_2."invoice_id" COLLATE BINARY = ?1
)
