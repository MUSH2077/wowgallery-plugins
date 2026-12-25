# Sign reviewed, generated sources using a Windows account-bound key.
# Output must contain the previous signed distribution from this channel.
[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidateSet('sites')][string]$Role,
  [Parameter(Mandatory)][string]$Source,
  [Parameter(Mandatory)][string]$Output,
  [Parameter(Mandatory)][string]$Dart,
  [string]$Packages='.dart_tool/package_config.json',
  [string]$MigrationFrom,
  [Parameter(Mandatory)][string]$Review,
  [string]$ConfirmRequest,
  [switch]$InitialRelease
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/delivery.ps1"
if ($InitialRelease) { throw 'This publisher already has a signed history' }
$pin = @{
  sites='d9e3850d0b48f272ee35628f8f1f2fa71f319f4a2e393f94662bddb37f877f16'
}[$Role]
$catalog = @(Get-Content -Raw -LiteralPath "$Source/catalog.json" | ConvertFrom-Json)
$baseIds = @('device','webdav','smb')
$allowedPublicSecrets = @{
  pixiv = @('8e79dad805f0f2b7028b30c327eab20daa9049883a81bd9ae2f3df3964fb0e3a')
}
foreach ($id in $catalog) {
  if ($id -cnotmatch '^[a-z][a-z0-9_.-]{0,63}$' -or $id -in $baseIds) {throw 'Invalid plugin ID'}
  $manifest=Get-Content -LiteralPath "$Source/$id/manifest.json" -Raw | ConvertFrom-Json
  if ($manifest.publisher -cne "wowgallery.$Role" -or $manifest.id -cne $id) {throw "Wrong publisher or ID for $id"}
  $sourceText = Get-Content -Raw -LiteralPath "$Source/$id/main.dart"
  $allowed = @($allowedPublicSecrets[$id])
  foreach ($m in [regex]::Matches($sourceText, "['""]client_secret['""]\s*:\s*['""]([a-zA-Z0-9_-]{8,})['""]")) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
      $digest = -join ($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($m.Groups[1].Value)) | ForEach-Object { $_.ToString('x2') })
    } finally { $sha.Dispose() }
    if ($digest -notin $allowed) { throw "Embedded OAuth secret in $id" }
  }
}
$options=@("--packages=$Packages","$PSScriptRoot/../release_source_plugins.dart",'--root',$Source,'--out',$Output,'--key-stdin','--publisher-sha256',$pin)
$action=if ($MigrationFrom) { 'migrate-sites' } else { 'sign-sites' }
$prior=if ($MigrationFrom) { $MigrationFrom } else { $Output }
$check = @("--packages=$Packages","$PSScriptRoot/../catalog_transition.dart")
if ($MigrationFrom) {
  $check += @('--check-migration',$MigrationFrom,$Source,$Output)
  $options += @('--migrate-from',$MigrationFrom)
} else {
  $check += @('--check-upgrade',$Output,$Source)
}
$expected = & $Dart @check
if ($LASTEXITCODE -or $expected -cnotmatch '^[a-f0-9]{64}$') {throw 'Site distribution was not approved'}
$inputs=@('--source',$Source,'--previous',$prior)
$plan=Invoke-DeliveryGate $action plan $Review '' $inputs
$fingerprint=$plan.request.inputs.signingSha256
if($plan.request.inputs.keySha256 -cne $pin){throw 'Publisher drift'}
if($fingerprint -cne $expected){throw 'Projection mismatch'}
if(!$ConfirmRequest){
  $plan | ConvertTo-Json -Depth 10
  return
}
$options+=@('--expected-input-sha256',$fingerprint)
$null=Invoke-DeliveryGate $action claim $Review $ConfirmRequest $inputs
$protected=[IO.File]::ReadAllBytes("$env:LOCALAPPDATA/WowGallery/Signing/$Role.dpapi")
$seed=[Security.Cryptography.ProtectedData]::Unprotect($protected,$null,'CurrentUser')
try {
  $null=Invoke-DeliveryGate $action check $Review $ConfirmRequest $inputs
  [Convert]::ToBase64String($seed) | & $Dart @options
  if($LASTEXITCODE){throw 'Catalog signing failed'}
} finally {
  [Array]::Clear($seed,0,$seed.Length)
}
Invoke-DeliveryGate $action finish $Review $ConfirmRequest @('--output',"$Output/index.json")
