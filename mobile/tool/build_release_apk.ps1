<#
.SYNOPSIS
  One-Click Production Release APK & Play Store AAB Builder for PromptCraft Gemini Mobile.
  Engineered by Eng. Ahmed Emad — ByteAhmed.
#>

$ErrorActionPreference = 'Stop'
$MobileDir = Split-Path -Parent $PSScriptRoot
$RootDir   = Split-Path -Parent $MobileDir

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   PromptCraft Gemini Mobile v2.0 — Release APK Builder   " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "`n[!] Flutter SDK was not found in PATH." -ForegroundColor Yellow
    Write-Host "    Install Flutter Stable from: https://docs.flutter.dev/get-started/install/windows/mobile" -ForegroundColor Gray
    Write-Host "    Or push this repository to GitHub to trigger .github/workflows/android-release.yml automatically!`n" -ForegroundColor Gray
    exit 1
}

Push-Location $MobileDir
try {
    Write-Host "`n[1/4] Fetching Flutter packages..." -ForegroundColor Blue
    flutter pub get

    Write-Host "`n[2/4] Running static analysis..." -ForegroundColor Blue
    flutter analyze --no-fatal-infos

    Write-Host "`n[3/4] Running unit & failover test suite..." -ForegroundColor Blue
    flutter test

    Write-Host "`n[4/4] Building optimized ARM64 & Universal Release APKs..." -ForegroundColor Blue
    flutter build apk --release --split-per-abi
    flutter build apk --release

    $Arm64Src = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk"
    $UnivSrc  = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-release.apk"

    $Arm64Dst = Join-Path $RootDir "PromptCraft_Gemini_Mobile_v2.0_arm64.apk"
    $UnivDst  = Join-Path $RootDir "PromptCraft_Gemini_Mobile_v2.0_universal.apk"

    if (Test-Path $Arm64Src) {
        Copy-Item $Arm64Src $Arm64Dst -Force
        Write-Host "`n[OK] ARM64 Release APK ready: $Arm64Dst" -ForegroundColor Green
    }
    if (Test-Path $UnivSrc) {
        Copy-Item $UnivSrc $UnivDst -Force
        Write-Host "[OK] Universal Release APK ready: $UnivDst" -ForegroundColor Green
    }
} finally {
    Pop-Location
}
