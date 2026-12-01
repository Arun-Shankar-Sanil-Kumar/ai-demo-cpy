---
name: query-tuning
description: "Use when: analyzing and optimizing PostgreSQL query performance. Covers EXPLAIN ANALYZE, reading query plans, index recommendations, and rewrite strategies. Trigger phrases: tune query, optimize SQL, explain analyze, slow query, add index, query performance."
---

# Skill: Query Tuning

How to analyze and improve query performance in PostgreSQL.

## Process

1. **Measure first.** Never tune without a baseline. Use `timings.json` from the benchmark run.
2. **Explain.** Run `EXPLAIN (ANALYZE, BUFFERS)` on each slow query.
3. **Diagnose.** Look for the expensive node: Seq Scan on a large table, Nested Loop over many rows, Sort spilling to disk, high `actual rows` vs `rows` estimate.
4. **Fix.** Apply the smallest change that helps: add an index, rewrite the query, or adjust the schema.
5. **Re-measure.** Re-run the benchmark and compare before/after.

## EXPLAIN ANALYZE

```sql
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT ...;
```

Read the plan bottom-up. Key signals:

| Signal | Meaning | Fix |
|--------|---------|-----|
| `Seq Scan` on a large table with a filter | Missing index | Add index on the filter column |
| `Nested Loop` with high row counts | Join order / missing index | Index the join key |
| `Sort` with `external merge Disk` | Sort spills to disk | Index the sort column or raise `work_mem` |
| `rows=X` vs `actual rows=Y` (large gap) | Stale stats | `ANALYZE <table>` |
| `Hash Join` with large hash | Large intermediate set | Filter earlier, add index |

## Index recommendations

- Index columns used in `WHERE`, `JOIN`, and `ORDER BY`.
- For multi-column filters, consider a composite index in selectivity order.
- For `ORDER BY col LIMIT n`, an index on `col` avoids a full sort.
- For anti-joins (`NOT EXISTS`), index the correlated column.
- Do not over-index: every index slows writes and costs space.

```sql
CREATE INDEX idx_<table>_<column> ON <table> (<column>);
```

## Rewrite strategies

- Replace `SELECT *` with explicit columns.
- Replace correlated subqueries with joins where possible.
- Replace `NOT IN (subquery)` with `NOT EXISTS` (NULL-safe).
- Push filters closer to the base tables.
- Use `EXISTS` instead of `COUNT(*) > 0` for existence checks.

## Output: `tuning_notes.md`

```markdown
# Query Tuning Notes

## Query 1: <intent>
**Before:** 120 ms
**Plan (before):** Seq Scan on <table> ...
**Diagnosis:** missing index on <fk_column>
**Change:** CREATE INDEX idx_<table>_<column> ON <table> (<column>);
**After:** 4 ms
**Plan (after):** Index Scan using idx_<table>_<column> ...

## Summary
| Query | Before (ms) | After (ms) | Change |
|-------|-------------|------------|--------|
| query_1 | 120 | 4 | index on <column> |
```

## Rules

- Always show before/after timings.
- Always show the plan evidence for the diagnosis.
- Recommend the **smallest** change that fixes the problem.
- Never drop or alter data to make a query faster.
- If a query is already fast, say so and move on.