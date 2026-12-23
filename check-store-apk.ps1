[CmdletBinding(DefaultParameterSetName = 'Phone')]
param(
    [Parameter(ParameterSetName = 'Phone')][string]$DeviceId,
    [Parameter(ParameterSetName = 'File', Mandatory)][string]$ApkPath
)

# Compare an existing installation with the signing record of the first release.
# No keystore access, login, app data, install, uninstall or upload is needed.
$ErrorActionPreference = 'Stop'
$package = 'com.aaryainnovtech.happywashroom'
$expected = '5EADF20C100D63AD5740733D8A883CF1424876609C16F05FE226419D24F1EAF3'
$sdk = $env:ANDROID_SDK_ROOT
if (!$sdk) { $sdk = $env:ANDROID_HOME }
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$bin = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Directory |
    Where-Object { $_.Name -as [version] } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (!$bin) { throw 'Android SDK Build Tools are required.' }
$temporary = $null
try {
    if ($PSCmdlet.ParameterSetName -eq 'Phone') {
        $adb = Join-Path $sdk 'platform-tools/adb.exe'
        $devices = @(& $adb devices | ForEach-Object {
            if ($_ -match '^(?!emulator-)(\S+)\s+device$') { $Matches[1] }
        })
        if (!$DeviceId -and $devices.Count -eq 1) { $DeviceId = $devices[0] }
        if (!$DeviceId -or $devices -notcontains $DeviceId) {
            throw 'Connect one authorized phone with the PhonePe installation or specify -DeviceId.'
        }
        $paths = @(& $adb -s $DeviceId shell pm path $package |
            Where-Object { $_.Trim() -match '^package:/data/app/.+/base\.apk$' })
        if ($LASTEXITCODE -or $paths.Count -ne 1) { throw 'Happy Washroom is not installed on this phone.' }
        $remote = $paths[0].Trim().Substring('package:'.Length)
        $source = & $adb -s $DeviceId shell pm list packages -i $package
        Write-Output "Android installer record: $source"
        $temporary = Join-Path ([IO.Path]::GetTempPath()) ("hw-store-" + [Guid]::NewGuid().ToString('N') + '.apk')
        & $adb -s $DeviceId pull $remote $temporary | Out-Null
        if ($LASTEXITCODE) { throw 'Could not copy the application package for verification.' }
        $ApkPath = $temporary
    }
    $file = (Resolve-Path -LiteralPath $ApkPath).Path
    $manifest = & (Join-Path $bin.FullName 'aapt.exe') dump badging $file
    $identity = @($manifest -match "^package: name='com\.aaryainnovtech\.happywashroom' ")
    if ($LASTEXITCODE -or $identity.Count -ne 1 -or ($manifest -match '^application-debuggable')) {
        throw 'Expected a Happy Washroom release APK.'
    }
    $certs = & (Join-Path $bin.FullName 'apksigner.bat') verify --print-certs $file
    $signers = @($certs -match '^Signer #\d+ certificate SHA-256 digest:')
    if ($LASTEXITCODE -or $signers.Count -ne 1 -or $signers[0] -ne "Signer #1 certificate SHA-256 digest: $expected") {
        throw 'Signing check failed. Verify the store signing configuration before release.'
    }
    Write-Output $identity[0]
    Write-Output "PASS - production package and original signing certificate match ($expected)."
    Write-Output 'Confirm the installer and version separately. This comparison alone does not establish store origin.'
} finally {
    if ($temporary -and (Test-Path -LiteralPath $temporary -PathType Leaf)) {
        Remove-Item -LiteralPath $temporary
    }
}
