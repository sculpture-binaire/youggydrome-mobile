# Regenerer les icones et le splash depuis les PNG inclus dans le depot.
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
foreach ($name in @('icon.png', 'icon_foreground.png')) {
    $assetPath = Join-Path $projectRoot "assets/images/$name"
    if (-not (Test-Path -LiteralPath $assetPath)) { throw "Image manquante : $assetPath" }
}
Push-Location $projectRoot
try {
    & dart run flutter_launcher_icons
    if ($LASTEXITCODE -ne 0) { throw 'Echec de generation des icones.' }
    & dart run flutter_native_splash:create
    if ($LASTEXITCODE -ne 0) { throw 'Echec de generation du splash.' }
} finally {
    Pop-Location
}
