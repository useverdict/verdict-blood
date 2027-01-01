-- op: query_0 | params: 2
SELECT DISTINCT rel_invoice_status_2."amount" AS v0
FROM "approvers" AS rel_approver_1
CROSS JOIN "invoice_status" AS rel_invoice_status_2
WHERE rel_approver_1."user_id" = $1::uuid
  AND rel_approver_1."invoice_id" COLLATE "C" = $2::text
  AND rel_invoice_status_2."amount" IS NOT NULL
  AND rel_invoice_status_2."invoice_id" COLLATE "C" = $2::text
  AND rel_invoice_status_2."open" = true

-- op: query_1 | params: 3
SELECT 1 AS v0
WHERE EXISTS (
  SELECT 1
  FROM "invoice_status" AS rel_invoice_status_1
  CROSS JOIN "approvers" AS rel_approver_2
  WHERE rel_invoice_status_1."invoice_id" COLLATE "C" = $1::text
    AND rel_invoice_status_1."amount" = $2::bigint
    AND rel_invoice_status_1."open" = true
    AND rel_approver_2."user_id" = $3::uuid
    AND rel_approver_2."invoice_id" COLLATE "C" = $1::text
)
