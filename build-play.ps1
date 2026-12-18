[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$ApiBase,
    [Parameter(Mandatory)][uri]$PrivacyUrl,
    [ValidateSet('com.aaryainnovtech.happywashroom')][string]$ApplicationId = 'com.aaryainnovtech.happywashroom',
    [switch]$Include32BitArm
)

$ErrorActionPreference = 'Stop'
foreach ($url in @($ApiBase, $PrivacyUrl)) {
    if (-not $url.IsAbsoluteUri -or $url.Scheme -ne 'https' -or $url.IsLoopback -or $url.UserInfo) {
        throw 'Supply company HTTPS URLs accessible from a customer phone.'
    }
}
if ($ApplicationId -notmatch '^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$' -or $ApplicationId -eq 'com.example.smartbuddy_ro') {
    throw 'Supply the final company application ID.'
}
if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'android/key.properties') -PathType Leaf)) {
    throw 'Configure the company upload key in android/key.properties before building for Play.'
}
$verifier = (Get-Command jarsigner -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
Push-Location $PSScriptRoot
try {
    $platforms = if ($Include32BitArm) { 'android-arm,android-arm64,android-x64' } else { 'android-arm64,android-x64' }
    flutter build appbundle --release "--target-platform=$platforms" "--dart-define=RO_API_BASE=$($ApiBase.AbsoluteUri)" "--dart-define=RO_PRIVACY_URL=$($PrivacyUrl.AbsoluteUri)"
    if ($LASTEXITCODE -ne 0) { throw 'Release compilation failed. Use the build log to identify the failing task.' }

    $bundle = (Resolve-Path 'build/app/outputs/bundle/release/app-release.aab').Path
    $manifest = [xml](Get-Content -Raw 'build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml')
    if ($manifest.manifest.package -cne $ApplicationId) { throw 'The built application ID differs from the requested ID. Check your Gradle properties.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($bundle)
    try {
        if (-not ($archive.Entries.FullName -match '^META-INF/[^/]+\.(RSA|DSA|EC)$')) { throw 'The bundle is unsigned.' }
    } finally { $archive.Dispose() }
    & $verifier -verify $bundle
    if ($LASTEXITCODE -ne 0) { throw 'Bundle signature verification failed.' }
    Write-Output "Signed bundle for internal testing: $bundle"
} finally {
    Pop-Location
}
