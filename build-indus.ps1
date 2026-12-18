[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$PrivacyUrl
)

$ErrorActionPreference = 'Stop'
if (!$PrivacyUrl.IsAbsoluteUri -or $PrivacyUrl.Scheme -ne 'https' -or $PrivacyUrl.IsLoopback -or $PrivacyUrl.UserInfo) {
    throw 'Provide the public HTTPS URL of the app privacy policy.'
}
if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'android/key.properties'))) {
    throw 'Restore the Happy Washroom signing configuration before building.'
}
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$bin = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory |
    Where-Object { $_.Name -as [version] } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (!$bin) { throw 'Install Android SDK Build Tools first.' }
$expectedCert = '5EADF20C100D63AD5740733D8A883CF1424876609C16F05FE226419D24F1EAF3'
Push-Location $PSScriptRoot
try {
    flutter build apk --release --no-tree-shake-icons --target-platform android-arm64 "--dart-define=RO_PRIVACY_URL=$($PrivacyUrl.AbsoluteUri)"
    if ($LASTEXITCODE) { throw 'Release compilation failed. See Flutter output.' }
    $apk = 'build/app/outputs/flutter-apk/app-release.apk'
    $signature = & (Join-Path $bin.FullName 'apksigner.bat') verify --print-certs $apk
    if ($LASTEXITCODE -or $signature -notcontains "Signer #1 certificate SHA-256 digest: $expectedCert") {
        throw 'The release APK did not verify against the Happy Washroom signing certificate.'
    }
    $manifest = & (Join-Path $bin.FullName 'aapt.exe') dump badging $apk
    if ($LASTEXITCODE -or !($manifest -match "^package: name='com\.aaryainnovtech\.happywashroom'") -or ($manifest -match '^application-debuggable')) {
        throw 'Unexpected package identity or debuggable build.'
    }
    $output = 'build/app/outputs/flutter-apk/happy-washroom-indus-release.apk'
    Copy-Item -LiteralPath $apk -Destination $output
    Get-FileHash -LiteralPath $output -Algorithm SHA256
} finally {
    Pop-Location
}
