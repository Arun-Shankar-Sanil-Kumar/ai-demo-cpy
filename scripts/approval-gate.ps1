<#
.SYNOPSIS
    PreToolUse hook: blocks schema generation until the data model is approved.

.DESCRIPTION
    Reads the hook payload from stdin. If the tool call is writing schema.sql (or
    invoking the Schema Creator), it checks for the approval marker file
    'data_model.approved'. If the marker is absent, it denies the tool call.

    Exit codes: 0 = allow, 2 = block.
#>
$ErrorActionPreference = "Stop"

$inputJson = [Console]::In.ReadAllText()
$payload = $null
try { $payload = $inputJson | ConvertFrom-Json } catch { }

$toolName = $payload.tool_name
$toolInput = $payload.tool_input | ConvertTo-Json -Compress -Depth 10

# Only gate schema generation.
$isSchemaWrite = $false
if ($toolInput -match "schema\.sql") { $isSchemaWrite = $true }
if ($toolName -match "Schema Creator") { $isSchemaWrite = $true }

if (-not $isSchemaWrite) {
    exit 0
}

$marker = "data_model.approved"
if (Test-Path $marker) {
    exit 0
}

$reason = "Approval gate: '$marker' not found. Review data_model.md and create the marker file to approve before generating schema.sql."
$output = @{
    hookSpecificOutput = @{
        hookEventName            = "PreToolUse"
        permissionDecision       = "deny"
        permissionDecisionReason = $reason
    }
}
$output | ConvertTo-Json -Depth 5 -Compress | Write-Output
exit 2