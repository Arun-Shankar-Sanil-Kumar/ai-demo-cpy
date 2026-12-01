<#
.SYNOPSIS
    Benchmarks each query in a .sql file and records wall-clock timings to timings.json.

.DESCRIPTION
    Splits queries.sql on statement-terminating semicolons (ignoring comments and
    blank lines), runs each statement with psql \timing, and writes a JSON array of
    { id, sql, ms, rows, status } to timings.json.

.PARAMETER QueriesFile
    Path to queries.sql. Defaults to queries.sql.

.PARAMETER OutputFile
    Path to the timings JSON. Defaults to timings.json.

.PARAMETER ConfigPath
    Optional path to the config file. Defaults to config/db.config.json.

.EXAMPLE
    ./scripts/benchmark.ps1 -QueriesFile queries.sql -OutputFile timings.json
#>
[CmdletBinding()]
param(
    [string]$QueriesFile = "queries.sql",
    [string]$OutputFile = "timings.json",
    [string]$ConfigPath = "config/db.config.json"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ConfigPath)) {
    throw "Config file not found: $ConfigPath."
}
if (-not (Test-Path $QueriesFile)) {
    throw "Queries file not found: $QueriesFile"
}

$cfg = Get-Content -Raw -Path $ConfigPath | ConvertFrom-Json
$env:PGPASSWORD = $cfg.password
if ($cfg.PSObject.Properties.Name.Contains("sslmode")) {
    $env:PGSSLMODE = $cfg.sslmode
}

# Split into statements: strip line comments, split on ';' at end of line.
$raw = Get-Content -Raw -Path $QueriesFile
$lines = $raw -split "`r?`n" | Where-Object { $_ -notmatch '^\s*--' -and $_.Trim() -ne '' }
$joined = ($lines -join "`n")
$statements = $joined -split ';\s*(?:\r?\n|$)' | Where-Object { $_.Trim() -ne '' }

$results = @()
$index = 0

foreach ($stmt in $statements) {
    $index++
    $sql = $stmt.Trim()
    $label = "query_$index"

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $output = & psql `
        --host=$($cfg.host) `
        --port=$($cfg.port) `
        --username=$($cfg.user) `
        --dbname=$($cfg.database) `
        --tuples-only `
        --no-align `
        --command=$sql 2>&1
    $sw.Stop()

    $status = if ($LASTEXITCODE -eq 0) { "ok" } else { "error" }
    $rowCount = if ($status -eq "ok") { ($output | Where-Object { $_ -ne '' }).Count } else { 0 }

    Write-Host ("[{0}] {1} ms  ({2})" -f $label, $sw.ElapsedMilliseconds, $status) -ForegroundColor $(if ($status -eq "ok") { "Green" } else { "Red" })

    $results += [pscustomobject]@{
        id     = $label
        sql    = $sql
        ms     = [int]$sw.ElapsedMilliseconds
        rows   = [int]$rowCount
        status = $status
    }
}

Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue

$results | ConvertTo-Json -Depth 5 | Set-Content -Path $OutputFile -Encoding UTF8
Write-Host "Wrote $($results.Count) timings to $OutputFile" -ForegroundColor Cyan