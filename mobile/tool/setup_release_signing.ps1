<#
.SYNOPSIS
  One-Time Persistent Release Keystore Generator for Prompt Gemini.
  Ensures every future APK update smoothly upgrades older installed versions on Android
  without signature mismatch errors.
#>

$ErrorActionPreference = 'Stop'
$MobileDir = Split-Path -Parent $PSScriptRoot
$KeystorePath = Join-Path $MobileDir "android\app\release-keystore.jks"
$KeyPropsPath = Join-Path $MobileDir "android\key.properties"
$Alias = "promptgemini"

if (-not (Get-Command keytool -ErrorAction SilentlyContinue)) {
    Write-Host "[!] 'keytool' (from JDK 17) was not found in PATH." -ForegroundColor Yellow
    Write-Host "    Install JDK 17 (Adoptium Temurin) or run keytool from Android Studio's jbr/bin folder." -ForegroundColor Gray
    exit 1
}

if (Test-Path $KeystorePath) {
    Write-Host "[!] A release keystore already exists at: $KeystorePath" -ForegroundColor Yellow
    Write-Host "    KEEP THIS FILE BACKED UP SAFELY! Deleting it breaks in-place updates for existing users." -ForegroundColor Red
} else {
    $StorePass = Read-Host "Enter a strong Keystore Password (save it safely!)"
    if ([string]::IsNullOrWhiteSpace($StorePass)) {
        Write-Host "Password cannot be empty." -ForegroundColor Red
        exit 1
    }

    & keytool -genkeypair -v `
        -keystore $KeystorePath `
        -alias $Alias `
        -keyalg RSA `
        -keysize 2048 `
        -validity 10000 `
        -storepass $StorePass `
        -keypass $StorePass `
        -dname "CN=ByteAhmed, OU=PromptGemini, O=ByteAhmed, C=EG"

    @"
storePassword=$StorePass
keyPassword=$StorePass
keyAlias=$Alias
storeFile=release-keystore.jks
"@ | Set-Content -Path $KeyPropsPath -Encoding ASCII

    Write-Host "`n[OK] Generated permanent keystore: $KeystorePath" -ForegroundColor Green
    Write-Host "[OK] Created local android/key.properties (ignored by git)." -ForegroundColor Green
}

$Bytes = [System.IO.File]::ReadAllBytes($KeystorePath)
$B64 = [Convert]::ToBase64String($Bytes)
$B64File = Join-Path $MobileDir "android\keystore_base64_FOR_GITHUB_SECRETS.txt"
Set-Content -Path $B64File -Value $B64 -NoNewline

Write-Host "`n================================================================" -ForegroundColor Cyan
Write-Host "  Add these 4 Secrets in GitHub -> Settings -> Secrets -> Actions:" -ForegroundColor Cyan
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host "  1. ANDROID_KEYSTORE_BASE64   -> Contents of: $B64File" -ForegroundColor White
Write-Host "  2. ANDROID_KEYSTORE_PASSWORD -> Your keystore password" -ForegroundColor White
Write-Host "  3. ANDROID_KEY_ALIAS         -> $Alias" -ForegroundColor White
Write-Host "  4. ANDROID_KEY_PASSWORD      -> Your keystore password" -ForegroundColor White
Write-Host "`n[!] Delete $B64File after copying it to GitHub Secrets, and back up release-keystore.jks safely!" -ForegroundColor Yellow
