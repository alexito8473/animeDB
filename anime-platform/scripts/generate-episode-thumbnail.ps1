param(
  [Parameter(Mandatory = $true)]
  [string] $ImagePath,

  [string] $OutputPath = (Join-Path $PSScriptRoot 'episode-thumbnail.generated.sql')
)

$templatePath = Join-Path $PSScriptRoot 'episode-thumbnail.sql'

if (-not (Test-Path $templatePath)) {
  throw "No se encontró la plantilla: $templatePath"
}

$resolvedImage = (Resolve-Path $ImagePath).Path
$base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($resolvedImage))

(Get-Content $templatePath -Raw).Replace('<BASE64>', $base64) |
  Set-Content $OutputPath -Encoding ASCII

Write-Host "Archivo generado: $OutputPath"
Write-Host "Ejecuta: psql -U anime_user -d anime_db -f `"$OutputPath`""
