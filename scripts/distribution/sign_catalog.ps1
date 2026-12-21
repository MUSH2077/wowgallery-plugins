# Sign reviewed, generated sources using a Windows account-bound key.
# Output must contain the previous signed distribution unless bootstrapping.
[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidateSet('base','sites')][string]$Role,
  [Parameter(Mandatory)][string]$Source,
  [Parameter(Mandatory)][string]$Output,
  [Parameter(Mandatory)][string]$Dart,
  [string]$Packages='client/.dart_tool/package_config.json',
  [string]$MigrationFrom,
  [switch]$InitialRelease
)
$ErrorActionPreference='Stop'
if ($MigrationFrom -and ($Role -ne 'sites' -or $InitialRelease)) {throw 'Migration requires an existing site channel'}
if ($InitialRelease -and $Role -eq 'sites') {throw 'The site publisher already has a signed history'}
$pin = @{
  base='4ec3e8ef3975e0e1f14c54a9a5bcfd8e323f70d839d67202255561e2f4053e75'
  sites='d9e3850d0b48f272ee35628f8f1f2fa71f319f4a2e393f94662bddb37f877f16'
}[$Role]
$catalog = @(Get-Content -Raw -LiteralPath "$Source/catalog.json" | ConvertFrom-Json)
$baseIds = @('device','webdav','smb')
if ($Role -eq 'base' -and (Compare-Object $baseIds $catalog)) {throw 'Unexpected base catalog'}
foreach ($id in $catalog) {
  if ($id -cnotmatch '^[a-z][a-z0-9_.-]{0,63}$' -or ($Role -eq 'sites' -and $id -in $baseIds)) {throw 'Invalid plugin ID'}
  $manifest=Get-Content -LiteralPath "$Source/$id/manifest.json" -Raw | ConvertFrom-Json
  if ($manifest.publisher -cne "wowgallery.$Role" -or $manifest.id -cne $id) {throw "Wrong publisher or ID for $id"}
  if ((Get-Content -Raw -LiteralPath "$Source/$id/main.dart") -match "['""]client_secret['""]\s*:\s*['""][a-zA-Z0-9_-]{8,}") {throw "Embedded OAuth secret in $id"}
}
$options=@("--packages=$Packages","$PSScriptRoot/../release_source_plugins.dart",'--root',$Source,'--out',$Output,'--key-stdin','--publisher-sha256',$pin)
if ($InitialRelease) {
  if ((Test-Path -LiteralPath $Output) -and (Get-ChildItem -Force -LiteralPath $Output)) {throw 'Initial release requires an empty directory'}
  $options+='--initial-release'
}
if ($Role -eq 'sites') {
  $check = @("--packages=$Packages","$PSScriptRoot/../catalog_transition.dart")
  if ($MigrationFrom) {
    $check += @('--check-migration',$MigrationFrom,$Source,$Output)
    $options += @('--migrate-from',$MigrationFrom)
  } else {
    $check += @('--check-upgrade',$Output,$Source)
  }
  $expected = & $Dart @check
  if ($LASTEXITCODE -or $expected -cnotmatch '^[a-f0-9]{64}$') {throw 'Site distribution was not approved'}
  $options+=@('--expected-input-sha256',$expected)
}
$protected=[IO.File]::ReadAllBytes("$env:LOCALAPPDATA/WowGallery/Signing/$Role.dpapi")
$seed=[Security.Cryptography.ProtectedData]::Unprotect($protected,$null,'CurrentUser')
try {
  [Convert]::ToBase64String($seed) | & $Dart @options
  if($LASTEXITCODE){throw 'Catalog signing failed'}
} finally {
  [Array]::Clear($seed,0,$seed.Length)
}
