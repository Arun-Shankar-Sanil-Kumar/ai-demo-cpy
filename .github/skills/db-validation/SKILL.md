---
name: db-validation
description: "Use when: validating that a PostgreSQL schema and its data match the business rules from a user story. Covers information_schema checks, constraint verification, row-count checks, and producing a PASS/FAIL validation report. Trigger phrases: validate schema, verify data, check constraints, business rule validation, data integrity check."
---

# Skill: DB Validation

How to independently verify that a schema and its data are correct from a business perspective. This skill is **project-agnostic** — derive all table names, columns, and rules from the current project's `data_model.md` and `schema.sql`.

## Principle

Validation must be **independent** of generation. Do not trust that the schema is correct because an agent wrote it — query the live database and prove it.

## Inputs

- `data_model.md` — the entities, relationships, and business rules to verify against.
- `schema.sql` — the DDL that was applied.
- The **live database** — the source of truth for validation.

## What to check

### 1. Schema structure
- Every entity in the data model has a table.
- Every table has a primary key.
- Every foreign key in the model exists as a real FK constraint.
- Every FK column has an index.
- M:N relationships use a junction table.

```sql
-- Tables
SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;

-- Columns per table
SELECT table_name, column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
ORDER BY table_name, ordinal_position;

-- Foreign keys
SELECT tc.table_name, kcu.column_name, ccu.table_name AS ref_table, ccu.column_name AS ref_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage ccu ON tc.constraint_name = ccu.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY' AND tc.table_schema = 'public';

-- Indexes
SELECT tablename, indexname, indexdef FROM pg_indexes WHERE schemaname = 'public';
```

### 2. Constraints
- CHECK constraints exist for every rule the model says is enforced by CHECK.
- UNIQUE constraints exist where the model requires them.
- NOT NULL is set on required columns.

```sql
SELECT conname, contype, pg_get_constraintdef(oid)
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace;
```

### 3. Data integrity
- Row counts per table are non-zero.
- No orphaned child rows (every FK resolves).
- No rows violate a business rule.

```sql
-- Row counts: build one UNION ALL branch per table in the schema.
-- Replace <table_1>, <table_2>, ... with the actual table names.
SELECT '<table_1>' AS t, count(*) FROM <table_1>
UNION ALL SELECT '<table_2>', count(*) FROM <table_2>;

-- Orphan check: for each FK (child.col -> parent.id), assert zero orphans.
-- Replace <child>, <child_fk_col>, <parent> with the actual names.
SELECT count(*) FROM <child> c
LEFT JOIN <parent> p ON p.id = c.<child_fk_col>
WHERE p.id IS NULL;
```

### 4. Business rules (from the data model)
For **each** rule listed in `data_model.md`, write a query that must return **zero** violating rows. Do not assume any particular rule — read them from the model.

Pattern:

```sql
-- Rule: <restate the rule from data_model.md>
-- Expectation: 0 rows
SELECT count(*) FROM <table> WHERE <violation_condition>;
```

Examples of the *pattern* (adapt to the actual model — do not copy these literally):
- A "value must be positive" rule → `SELECT count(*) FROM <table> WHERE <col> <= 0;`
- A "state X requires field Y" rule → `SELECT count(*) FROM <table> WHERE <state_col> = 'X' AND <field> IS NULL;`
- A "no duplicates within a group" rule → `SELECT count(*) FROM (SELECT <group_col>, <item_col>, count(*) FROM <table> GROUP BY 1,2 HAVING count(*) > 1) d;`

## Output: `validation_report.md`

```markdown
# Validation Report

status: PASS | FAIL

## Schema checks
| Check | Result | Evidence |
|-------|--------|----------|
| All entities have tables | PASS | <n> tables found |
| Every FK has an index | PASS | <n> indexes found |
| ... | ... | ... |

## Data checks
| Check | Result | Evidence |
|-------|--------|----------|
| Row counts non-zero | PASS | <table>=<n>, ... |
| No orphaned rows | PASS | 0 orphans |
| ... | ... | ... |

## Business rule checks
| Rule | Query | Violations | Result |
|------|-------|-----------|--------|
| <rule from data_model.md> | SELECT count(*) ... | 0 | PASS |

## Summary
<one paragraph: overall verdict and any failures>
```

## Rules

- Derive every table name, column, and rule from the current project's `data_model.md` / `schema.sql`. Never hardcode names from another project.
- Every check must show **evidence** (a count, a query result), not just a verdict.
- If any check fails, `status: FAIL` and list the failures explicitly.
- Run checks against the **live** database, not the SQL files.
- Do not modify the schema or data during validation.