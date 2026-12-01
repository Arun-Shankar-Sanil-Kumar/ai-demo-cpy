---
name: query-authoring
description: "Use when: writing business SQL queries from a user story and/or UI mockup against a known schema. Covers deriving queries from business intent, naming conventions, and producing a queries.sql file. Trigger phrases: write queries, author SQL, business queries, generate queries from story, query from UI mockup."
---

# Skill: Query Authoring

How to turn business intent into a set of well-formed SQL queries.

## Inputs

- **Business intent** (what to ask): the user story, plus a UI mockup (screenshots or description) as supplementary hints.
- **Schema context** (what to query against): `schema.sql` and `data_model.md`.

## Process

1. **Extract query intents.** Read the user story and list every question the business needs answered. Examples of the *kinds* of intent (adapt to the actual domain):
   - A list of records for an owner → list query.
   - A count of child records per parent → aggregate query.
   - Records that have no related records → anti-join query.
2. **Use the UI mockup as hints.** A screen implies queries: a filtered list implies a `WHERE`; a sort implies `ORDER BY`; a count badge implies `COUNT(*)`. Treat these as *supplementary* — never invent a query from a screenshot alone.
3. **Map each intent to tables/columns** from `schema.sql`. Use only real table and column names.
4. **Write the SQL.** One statement per intent, terminated with `;`.
5. **Cover the range:** at least one simple list, one join, one aggregate, and one filter/sort query.

## Output: `queries.sql`

```sql
-- Query 1: <business intent>
-- Source: <user story section / UI screen>
SELECT ...
FROM ...
WHERE ...
ORDER BY ...;

-- Query 2: <business intent>
...
```

## Conventions

- One query per statement, each preceded by a `-- Query N: <intent>` comment.
- Use explicit column lists (avoid `SELECT *`).
- Use meaningful aliases.
- Use `ORDER BY` for list queries so results are deterministic.
- Prefer standard SQL; use PostgreSQL features only when they help.
- Do not add indexes or DDL here — that is the tuner's job.

## Rules

- Only reference tables/columns that exist in `schema.sql`.
- Every query must map to a stated business intent — no filler queries.
- If the user provides their own `queries.sql`, use it as-is and do not overwrite it.
- Keep queries readable; the tuner will optimize them later.