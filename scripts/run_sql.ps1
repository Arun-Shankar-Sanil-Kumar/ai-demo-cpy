<#
.SYNOPSIS
    Executes a .sql file against PostgreSQL using credentials from config/db.config.json.

.DESCRIPTION
    Reads config/db.config.json (or config/.env as fallback), builds the psql
    connection, and runs the given SQL file. Stops on the first error (ON_ERROR_STOP=1).

.PARAMETER SqlFile
    Path to the .sql file to execute.

.PARAMETER ConfigPath
    Optional path to the config file. Defaults to config/db.config.json.

.EXAMPLE
    ./scripts/run_sql.ps1 -SqlFile schema.sql
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SqlFile,

    [string]$ConfigPath = "config/db.config.json"
)

$ErrorActionPreference = "Stop"

function Get-DbConfig {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        throw "Config file not found: $Path. Copy config/db.config.example.json to config/db.config.json and fill in credentials."
    }

    $cfg = Get-Content -Raw -Path $Path | ConvertFrom-Json
    foreach ($key in @("host", "port", "database", "user", "password")) {
        if (-not $cfg.PSObject.Properties.Name.Contains($key)) {
            throw "Config file is missing required key: '$key'."
        }
    }
    return $cfg
}

if (-not (Test-Path $SqlFile)) {
    throw "SQL file not found: $SqlFile"
}

$cfg = Get-DbConfig -Path $ConfigPath

$env:PGPASSWORD = $cfg.password
if ($cfg.PSObject.Properties.Name.Contains("sslmode")) {
    $env:PGSSLMODE = $cfg.sslmode
}

Write-Host "Connecting to $($cfg.host):$($cfg.port)/$($cfg.database) as $($cfg.user) ..." -ForegroundColor Cyan
Write-Host "Executing $SqlFile ..." -ForegroundColor Cyan

& psql `
    --host=$($cfg.host) `
    --port=$($cfg.port) `
    --username=$($cfg.user) `
    --dbname=$($cfg.database) `
    --set=ON_ERROR_STOP=1 `
    --file=$SqlFile

$exitCode = $LASTEXITCODE
Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue

if ($exitCode -ne 0) {
    Write-Error "psql failed with exit code $exitCode."
    exit $exitCode
}

Write-Host "Done: $SqlFile executed successfully." -ForegroundColor Green
exit 0