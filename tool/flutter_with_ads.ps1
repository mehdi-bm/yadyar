$ErrorActionPreference = 'Stop'
$FlutterArguments = @($args)
if ($FlutterArguments.Count -eq 0) {
    $FlutterArguments = @('run')
}
$projectRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $projectRoot 'dart_define.json'

if (-not (Test-Path -LiteralPath $configPath)) {
    throw 'Copy dart_define.example.json to dart_define.json and fill in the advertising API keys before running or building the app.'
}

$adsSettings = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($key in @('ADS_API_KEY', 'ADS_EXTERNAL_APP_API_KEY')) {
    $value = [string]$adsSettings.$key
    if ([string]::IsNullOrWhiteSpace($value) -or $value.Trim() -eq 'REPLACE_ME') {
        throw "Set $key in dart_define.json before running or building the app."
    }
}

Push-Location -LiteralPath $projectRoot
$previousDebug = [Environment]::GetEnvironmentVariable('DEBUG', 'Process')
try {
    # Gradle's Windows launcher echoes all arguments when DEBUG is set,
    # including encoded API keys passed by Flutter.
    [Environment]::SetEnvironmentVariable('DEBUG', $null, 'Process')
    & flutter @FlutterArguments "--dart-define-from-file=$configPath"
    $flutterExitCode = $LASTEXITCODE
} finally {
    [Environment]::SetEnvironmentVariable('DEBUG', $previousDebug, 'Process')
    Pop-Location
}
exit $flutterExitCode
