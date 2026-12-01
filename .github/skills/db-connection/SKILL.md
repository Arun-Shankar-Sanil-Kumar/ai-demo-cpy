---
name: db-connection
description: "Use when: connecting to PostgreSQL, reading DB credentials from a config file, or running SQL files with psql. Covers the config/db.config.json format, the run_sql.ps1 wrapper, and safe credential handling. Trigger phrases: connect to postgres, db config, run sql file, psql connection, database credentials."
---

# Skill: DB Connection

How to connect to PostgreSQL and execute SQL files in this workspace.

## Config file

Credentials live in `config/db.config.json` (git-ignored). Template: `config/db.config.example.json`.

```json
{
  "host": "localhost",
  "port": 5432,
  "database": "your_database",
  "user": "postgres",
  "password": "CHANGE_ME",
  "sslmode": "prefer"
}
```

Required keys: `host`, `port`, `database`, `user`, `password`. Optional: `sslmode`.

## Running a SQL file

Use the wrapper — it reads the config and sets `PGPASSWORD` for the call only:

```powershell
./scripts/run_sql.ps1 -SqlFile schema.sql
./scripts/run_sql.ps1 -SqlFile mock_data.sql
```

The wrapper runs `psql` with `--set=ON_ERROR_STOP=1`, so it stops on the first error and returns a non-zero exit code.

## Running an ad-hoc query

```powershell
$cfg = Get-Content -Raw config/db.config.json | ConvertFrom-Json
$env:PGPASSWORD = $cfg.password
psql --host=$($cfg.host) --port=$($cfg.port) --username=$($cfg.user) --dbname=$($cfg.database) --command="SELECT 1;"
Remove-Item Env:\PGPASSWORD
```

## Rules

- **Never** print, log, or commit the password. Never echo `config/db.config.json`.
- **Never** commit `config/db.config.json` or `config/.env` — only the `.example` files.
- Always clear `PGPASSWORD` after use.
- If the config is missing, tell the user to copy `config/db.config.example.json` to `config/db.config.json` and fill it in. Do not invent credentials.
- Prefer `scripts/run_sql.ps1` over raw `psql` so error handling stays consistent.

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `Config file not found` | No `config/db.config.json` | Copy from the example and fill in |
| `password authentication failed` | Wrong credentials | Fix `config/db.config.json` |
| `could not connect to server` | DB not running / wrong host/port | Start Postgres or fix host/port |
| `psql: command not found` | psql not on PATH | Install PostgreSQL client tools |