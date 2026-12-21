# Run from a reviewed private plugin checkout. No network or Git writes without -Publish.
[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$Distribution,
 [Parameter(Mandatory)][string]$Stage,
 [Parameter(Mandatory)][string]$Dart,
 [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedIndex,
 [switch]$Publish
)
$ErrorActionPreference='Stop'
function Assert-WowBaseline {
 if((Get-FileHash "$Distribution/index.json").Hash -ne $ExpectedIndex){throw 'Distribution changed. Reconcile and re-sign.'}
 $dirty=git -C $Distribution status --porcelain
 if($LASTEXITCODE -or $dirty){throw 'Use a clean distribution checkout'}
}
# Copy only the entries named by the already verified, pinned index.
# The signing preflight re-verifies the full staged snapshot before key access.
function Copy-WowPredecessor {
 New-Item -ItemType Directory -Path $Stage|Out-Null
 Copy-Item -LiteralPath "$Distribution/index.json" -Destination $Stage
 if((Get-FileHash -LiteralPath "$Stage/index.json").Hash -ne $ExpectedIndex){throw 'Changed predecessor'}
 $previous=(Get-Content -Raw -LiteralPath "$Stage/index.json" -Encoding UTF8|ConvertFrom-Json).payload | ConvertFrom-Json
 New-Item -ItemType Directory -Path "$Stage/packages"|Out-Null
 foreach($entry in $previous.plugins) {
   if($entry.url -cnotmatch '^packages/[a-z0-9_.-]+\.wgp$'){throw 'Unsafe predecessor URL'}
   $path="$Distribution/$($entry.url)"
   $item=Get-Item -LiteralPath $path -Force
   if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 4MB){throw 'Invalid predecessor package'}
   Copy-Item -LiteralPath $path -Destination "$Stage/packages"
 }
}
function Assert-WowInputs {
 $current=& $Dart scripts/release_admission.dart --check-signing $signingRoot "$Distribution/index.json"
 if($LASTEXITCODE -or !$current -or $current -cne $approvedInputs){throw 'Changed or unapproved signing inputs'}
}
function Test-WowCatalog([string]$Location,[string[]]$Options) {
 & $Dart scripts/verify_repository.dart $Location @Options
 if($LASTEXITCODE){throw 'Catalog verification failed'}
}
function Send-WowCommit([string]$Message) {
 git -C $Distribution commit -m $Message
 if($LASTEXITCODE){throw 'Commit failed'}
 git -C $Distribution push origin HEAD:refs/heads/main
 if($LASTEXITCODE){throw 'Publish stopped. Reconcile with main before retrying.'}
}
$stagePath=[IO.Path]::GetFullPath($Stage)
$distPath=[IO.Path]::GetFullPath($Distribution).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if($stagePath.StartsWith($distPath,[StringComparison]::OrdinalIgnoreCase)){throw 'Stage cannot be inside the distribution'}
if(Test-Path -LiteralPath $Stage){throw 'Choose a fresh staging path outside both repositories'}
$dirty=git status --porcelain
if($LASTEXITCODE -or $dirty){throw 'Use a clean source checkout'}
$revision=git rev-parse HEAD
Assert-WowBaseline
& $Dart scripts/build_source_plugins.dart --check
if($LASTEXITCODE){throw 'Stale plugin output'}
& $Dart scripts/catalog_contract.dart
if($LASTEXITCODE){throw 'Source contract failed'}
Test-WowCatalog $Distribution @()
# Derive both projections from the reviewed checkout before any network
# activity or request for signing credentials. Never use the whole catalog.
$inputs="$Stage.inputs"
& $Dart scripts/release_admission.dart --stage-release $inputs "$Distribution/index.json"
if($LASTEXITCODE){throw 'Release stopped before signing. Check source and distribution decisions with --plan.'}
$signingRoot="$inputs/signing/plugins"
$approvedInputs=& $Dart scripts/release_admission.dart --check-signing $signingRoot "$Distribution/index.json"
if($LASTEXITCODE -or $approvedInputs -cnotmatch '^[a-f0-9]{64}$'){throw 'Distribution admission failed'}
if($Publish) {
 $remote=git -C $Distribution remote get-url --push origin
 if($LASTEXITCODE -or $remote -cnotin @('https://github.com/MUSH2077/wowgallery-plugin-repo.git','git@github.com:MUSH2077/wowgallery-plugin-repo.git')){throw 'Unexpected publishing target'}
 $branch=git -C $Distribution branch --show-current
 if($LASTEXITCODE -or $branch -ne 'main'){throw 'Wrong distribution branch'}
 Test-WowCatalog $Distribution @('--remote')
}
Copy-WowPredecessor
& ./scripts/distribution/sign_catalog.ps1 -Role sites -Source $signingRoot -Output $Stage -Dart $Dart -Packages .dart_tool/package_config.json
Assert-WowInputs
Test-WowCatalog $Stage @('--source-root',$signingRoot)
$old=(Get-Content -Raw "$Distribution/index.json"|ConvertFrom-Json).payload | ConvertFrom-Json
$new=(Get-Content -Raw "$Stage/index.json"|ConvertFrom-Json).payload | ConvertFrom-Json
if($new.generation -ne ($old.generation+1)){throw 'Unexpected generation'}
$changed=@($new.plugins|Where-Object {$_.sha256 -notin $old.plugins.sha256})
Write-Output "Changed packages: $($changed.id -join ', ')"
& $Dart scripts/catalog_transition.dart --verify-upgrade $Distribution $signingRoot $Stage
if($LASTEXITCODE){throw 'Continuity check failed'}
if(!$Publish){Write-Output 'Local signing rehearsal complete. Distribution unchanged.';return}
if(!$changed.Count){throw 'Nothing to publish'}
# A proposal is generated outside Git. Require independent approval in the
# source checkout before the first package can be uploaded.
& $Dart scripts/plugin_release_lock.dart --source-root $signingRoot --distribution $Stage
if($LASTEXITCODE){throw 'Signed candidate differs from reviewed source lock'}
Assert-WowBaseline
Assert-WowInputs
foreach($item in $changed) {
 $target="$Distribution/$($item.url)"
 if(Test-Path -LiteralPath $target){
   if((Get-FileHash $target).Hash -ne $item.sha256){throw 'Refusing to replace immutable package'}
 }else{
   Copy-Item -LiteralPath "$Stage/$($item.url)" -Destination $target
 }
 git -C $Distribution add -- $item.url
 if($LASTEXITCODE){throw 'Cannot stage package'}
}
git -C $Distribution diff --cached --quiet
if($LASTEXITCODE -eq 1){Send-WowCommit "Publish packages from $revision"}elseif($LASTEXITCODE){throw 'Cannot inspect packages'}
# A missed CDN readback leaves the previous index active. Keep all old packages.
Assert-WowInputs
Test-WowCatalog $Stage @('--source-root',$signingRoot,'--remote','--packages-only')
Assert-WowBaseline
Test-WowCatalog $Distribution @('--remote')
Copy-Item "$Stage/index.json" "$Distribution/index.json" -Force
git -C $Distribution add -- index.json
if($LASTEXITCODE){throw 'Cannot stage index'}
Send-WowCommit "Activate generation $($new.generation) from $revision"
Test-WowCatalog $Distribution @('--remote','--source-root',$signingRoot)
