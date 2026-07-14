$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
& dart run (Join-Path $projectRoot 'tool/package.dart') windows
exit $LASTEXITCODE
