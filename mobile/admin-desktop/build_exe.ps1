<#
.SYNOPSIS
  Optional 1-click standalone Windows .exe builder for Prompt Gemini Admin Console.
#>
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Pip = Join-Path $Root ".venv\Scripts\pip.exe"
$PyInstaller = Join-Path $Root ".venv\Scripts\pyinstaller.exe"

if (-not (Test-Path $PyInstaller)) {
    Write-Host "[*] Installing PyInstaller into local .venv..." -ForegroundColor Cyan
    & $Pip install --quiet pyinstaller
}

$LogoPng = Join-Path (Split-Path -Parent $Root) "assets\branding\logo.png"
$ArgsList = @(
    "--noconfirm",
    "--onefile",
    "--windowed",
    "--name", "PromptGeminiAdmin",
    "--clean"
)
if (Test-Path $LogoPng) {
    $ArgsList += @("--add-data", "$LogoPng;assets/branding")
}
$ArgsList += (Join-Path $Root "main.py")

Push-Location $Root
try {
    & $PyInstaller @ArgsList
    Write-Host "`n[OK] Built standalone EXE at: $Root\dist\PromptGeminiAdmin.exe" -ForegroundColor Green
} finally {
    Pop-Location
}
