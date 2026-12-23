param([string]$DeviceId)

$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $devices = @(adb devices | ForEach-Object {
        if ($_ -match '^(\S+)\s+device$') { $Matches[1] }
    })
    if ($LASTEXITCODE -ne 0) { throw 'ADB could not list Android devices.' }
    if (!$DeviceId) {
        $phones = @($devices | Where-Object { $_ -notlike 'emulator-*' })
        $choices = if ($phones.Count) { $phones } else { $devices }
        if (@($choices).Count -ne 1) {
            throw 'Connect one authorized Android device or pass -DeviceId with its ADB serial.'
        }
        $DeviceId = @($choices)[0]
    }
    if ($devices -notcontains $DeviceId) { throw "Android device $DeviceId is unavailable or unauthorized." }
    Add-Type -AssemblyName System.Net.Http
    $client = [Net.Http.HttpClient]::new()
    try {
        $client.Timeout = [TimeSpan]::FromSeconds(5)
        $response = $client.GetAsync('http://127.0.0.1:5000/api/health').GetAwaiter().GetResult()
        if (!$response.IsSuccessStatusCode) {
            $health = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
            if ([int]$response.StatusCode -eq 503 -and $health.database -eq 'ready' -and $health.mqtt -eq 'disconnected') {
                Write-Warning 'Live telemetry is offline. Starting with the available outlet database.'
            } else { throw 'The outlet database is unavailable.' }
        }
    } finally { $client.Dispose() }
    adb -s $DeviceId reverse tcp:5000 tcp:5000
    if ($LASTEXITCODE -ne 0) { throw "USB or wireless port forwarding failed on $DeviceId." }
    flutter run -d $DeviceId --debug --dart-define=RO_API_BASE=http://127.0.0.1:5000/api/v1/ --dart-define=RO_PRIVACY_URL=https://aaryainnovtech.com/p2t/privacy-policy
    if ($LASTEXITCODE -ne 0) { throw "Flutter failed to run on $DeviceId." }
} finally {
    Pop-Location
}
