export function conformanceArgs(suite, dialect) {
  if (suite === "negative") return [];
  return [
    "--dialect",
    dialect,
    "--require-telemetry",
    "--quality-gates",
    "--max-union-branches",
    "10",
    "--max-repeated-table-refs",
    "4",
    "--max-sql-bytes",
    "12000",
    ...(suite === "scenarios" ? [] : ["--include-prove"]),
  ];
}
