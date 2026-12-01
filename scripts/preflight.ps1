<#
.SYNOPSIS
    Preflight checks for Workflow B (Performance / Tuning).

.DESCRIPTION
    Verifies that Workflow A completed successfully and the database is ready before
    any query authoring or benchmarking begins. Fails fast with a clear message.

    Checks:
      1. Workflow A artifacts exist: schema.sql, mock_data.sql, validation_report.md
      2. validation_report.md reports PASS (not FAIL)
      3. config/db.config.json exists
      4. psql can connect to the database
      5. Target tables exist and are non-empty

.PARAMETER ConfigPath
    Optional path to the config file. Defaults to config/db.config.json.

.EXAMPLE
    ./scripts/preflight.ps1
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = "config/db.config.json"
)

$ErrorActionPreference = "Stop"
$failures = @()

function Fail([string]$msg) {
    $script:failures += $msg
    Write-Host "  [FAIL] $msg" -ForegroundColor Red
}
function Pass([string]$msg) {
    Write-Host "  [ OK ] $msg" -ForegroundColor Green
}

Write-Host "Preflight: Workflow B (Performance / Tuning)" -ForegroundColor Cyan
Write-Host "--------------------------------------------"

# 1. Artifacts
Write-Host "1. Checking Workflow A artifacts..."
foreach ($f in @("schema.sql", "mock_data.sql", "validation_report.md")) {
    if (Test-Path $f) { Pass "$f exists" } else { Fail "$f is missing - run Workflow A first" }
}

# 2. Validation PASS
Write-Host "2. Checking validation result..."
if (Test-Path "validation_report.md") {
    $report = Get-Content -Raw "validation_report.md"
    if ($report -match "(?im)^\s*status\s*:\s*PASS" -or $report -match "(?im)\bPASS\b") {
        if ($report -match "(?im)^\s*status\s*:\s*FAIL" -or $report -match "(?im)\bFAIL\b") {
            Fail "validation_report.md reports FAIL"
        } else {
            Pass "validation_report.md reports PASS"
        }
    } else {
        Fail "validation_report.md does not contain a PASS status"
    }
} else {
    Fail "validation_report.md missing - cannot confirm validation"
}

# 3. Config
Write-Host "3. Checking DB config..."
if (Test-Path $ConfigPath) { Pass "$ConfigPath exists" } else { Fail "$ConfigPath is missing" }

# 4 & 5. Connectivity + data
if (Test-Path $ConfigPath) {
    $cfg = Get-Content -Raw -Path $ConfigPath | ConvertFrom-Json
    $env:PGPASSWORD = $cfg.password
    if ($cfg.PSObject.Properties.Name.Contains("sslmode")) { $env:PGSSLMODE = $cfg.sslmode }

    Write-Host "4. Checking DB connectivity..."
    $conn = & psql --host=$($cfg.host) --port=$($cfg.port) --username=$($cfg.user) --dbname=$($cfg.database) --tuples-only --no-align --command="SELECT 1;" 2>&1
    if ($LASTEXITCODE -eq 0) { Pass "connected to $($cfg.host):$($cfg.port)/$($cfg.database)" } else { Fail "cannot connect: $conn" }

    if ($LASTEXITCODE -eq 0) {
        Write-Host "5. Checking tables have data..."
        $tables = & psql --host=$($cfg.host) --port=$($cfg.port) --username=$($cfg.user) --dbname=$($cfg.database) --tuples-only --no-align --command="SELECT tablename FROM pg_tables WHERE schemaname='public';" 2>&1
        $tableList = $tables | Where-Object { $_ -ne '' }
        if ($tableList.Count -eq 0) {
            Fail "no tables found in schema 'public'"
        } else {
            foreach ($t in $tableList) {
                $cnt = & psql --host=$($cfg.host) --port=$($cfg.port) --username=$($cfg.user) --dbname=$($cfg.database) --tuples-only --no-align --command="SELECT count(*) FROM public.\"$t\";" 2>&1
                if ([int]$cnt -gt 0) { Pass "table '$t' has $cnt rows" } else { Fail "table '$t' is empty" }
            }
        }
    }

    Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue
}

Write-Host "--------------------------------------------"
if ($failures.Count -gt 0) {
    Write-Host "PREFLIGHT FAILED ($($failures.Count) issue(s)). Aborting Workflow B." -ForegroundColor Red
    exit 2
}

Write-Host "PREFLIGHT PASSED. Workflow B may proceed." -ForegroundColor Green
exit 0