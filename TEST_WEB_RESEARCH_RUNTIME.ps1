# GK Studio V3 - Web Research runtime validation
[CmdletBinding()]
param(
    [switch]$Live,
    [string]$Query = "Find the current official Gemini 3.5 Flash-Lite API documentation and list the source URLs."
)

$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot

Write-Host ""
Write-Host "=== GK STUDIO V3 WEB RESEARCH VALIDATION ===" -ForegroundColor Cyan
Write-Host "Project: $PSScriptRoot"
Write-Host ""

$requiredFiles = @(
    "config.py",
    "gateway.py",
    "websearch.py",
    "web_research.py",
    "web_guard.py",
    "web_evidence.py",
    "static\index.html",
    "static\js\ui.js"
)

Write-Host "[1/4] Required files..." -ForegroundColor Yellow
$missing = @()
foreach ($file in $requiredFiles) {
    if (Test-Path -LiteralPath $file -PathType Leaf) {
        Write-Host "[OK] $file" -ForegroundColor Green
    } else {
        Write-Host "[MISSING] $file" -ForegroundColor Red
        $missing += $file
    }
}
if ($missing.Count -gt 0) {
    throw "Required Web Research files are missing. No files were changed."
}

Write-Host ""
Write-Host "[2/4] Python syntax compilation..." -ForegroundColor Yellow
$pythonFiles = @(
    ".\config.py",
    ".\gateway.py",
    ".\websearch.py",
    ".\web_research.py",
    ".\web_guard.py",
    ".\web_evidence.py"
)
& python -m py_compile @pythonFiles
if ($LASTEXITCODE -ne 0) {
    throw "Python compilation failed. Exit code: $LASTEXITCODE"
}
Write-Host "[OK] Python syntax compilation completed." -ForegroundColor Green

Write-Host ""
Write-Host "[3/4] Imports, API key presence and UI/backend wiring..." -ForegroundColor Yellow
$checkCode = @'
import config
import web_research
import websearch
from web_guard import apply_web_guard
from web_evidence import build_evidence_ledger, build_consistency_report

print("Web engine:", web_research.GEMINI_MODEL)
print("Gemini API key:", "PRESENT" if bool(config.GEMINI_API_KEY) else "MISSING")
print("Web wrapper:", "OK" if callable(websearch.perform_web_search) else "MISSING")
print("Evidence and guard imports: OK")
'@
& python -c $checkCode
if ($LASTEXITCODE -ne 0) {
    throw "Python import validation failed. Exit code: $LASTEXITCODE"
}

$gatewayImport = Select-String -Path ".\gateway.py" -Pattern "from websearch import perform_web_search"
$gatewayCall = Select-String -Path ".\gateway.py" -Pattern "web_context = perform_web_search"
$uiApproval = Select-String -Path ".\static\js\ui.js" -Pattern "showWebApproval"
$uiPayload = Select-String -Path ".\static\js\ui.js" -Pattern "web_search:"

if (-not $gatewayImport -or -not $gatewayCall -or -not $uiApproval -or -not $uiPayload) {
    throw "Web Research UI/backend integration check failed."
}
Write-Host "[OK] UI approval flow and gateway integration are present." -ForegroundColor Green

if (-not $Live) {
    Write-Host ""
    Write-Host "[SKIPPED] Live Gemini request was not run." -ForegroundColor DarkYellow
    Write-Host "To run one real web research request, add the -Live switch."
    Write-Host "A live request can consume API/search quota and may incur charges depending on the Google project tier."
} else {
    Write-Host ""
    Write-Host "[4/4] Live Gemini web research request..." -ForegroundColor Yellow

    if (-not $Query.Trim()) {
        throw "Live query cannot be empty."
    }

    $env:WEB_RESEARCH_TEST_QUERY = $Query
    try {
        $liveCode = @'
import os
import sys
from websearch import perform_web_search

query = os.environ.get("WEB_RESEARCH_TEST_QUERY", "").strip()
result = perform_web_search(query)
print(result[:12000])
if result.startswith("[WEB ARASTIRMA HATASI]"):
    sys.exit(2)
'@
        & python -c $liveCode
        if ($LASTEXITCODE -ne 0) {
            throw "Live web research failed. Exit code: $LASTEXITCODE"
        }
        Write-Host "[OK] Live web research returned a report." -ForegroundColor Green
    } finally {
        Remove-Item Env:\WEB_RESEARCH_TEST_QUERY -ErrorAction SilentlyContinue
    }
}

Write-Host ""
Write-Host "VALIDATION COMPLETED." -ForegroundColor Green
