# Normal successors only. Plan by default. Publication consumes an existing signed stage.
[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$Distribution,
 [Parameter(Mandatory)][string]$Stage,
 [Parameter(Mandatory)][string]$Dart,
 [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedIndex,
 [Parameter(Mandatory)][string]$Review,
 [string]$ConfirmRequest,
 [switch]$Publish
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/delivery.ps1"
. "$PSScriptRoot/push_guard.ps1"
function Assert-WowBaseline {
 if((Get-FileHash "$Distribution/index.json").Hash -ne $ExpectedIndex){throw 'Distribution changed. Stop and reconcile the signed generation.'}
 $dirty=git -C $Distribution status --porcelain
 if($LASTEXITCODE -or $dirty){throw 'Use a clean distribution checkout'}
}
# Copy only the entries named by the already verified, pinned index.
# The signing preflight re-verifies the full staged snapshot before key access.
function Copy-WowPredecessor([string]$Location) {
 New-Item -ItemType Directory -Path $Location|Out-Null
 Copy-Item -LiteralPath "$Distribution/index.json" -Destination $Location
 if((Get-FileHash -LiteralPath "$Location/index.json").Hash -ne $ExpectedIndex){throw 'Changed predecessor'}
 $previous=(Get-Content -Raw -LiteralPath "$Location/index.json" -Encoding UTF8|ConvertFrom-Json).payload | ConvertFrom-Json
 New-Item -ItemType Directory -Path "$Location/packages"|Out-Null
 foreach($entry in $previous.plugins) {
   if($entry.url -cnotmatch '^packages/[a-z0-9_.-]+\.wgp$'){throw 'Unsafe predecessor URL'}
   $path="$Distribution/$($entry.url)"
   $item=Get-Item -LiteralPath $path -Force
   if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 4MB){throw 'Invalid predecessor package'}
   Copy-Item -LiteralPath $path -Destination "$Location/packages"
 }
}
function Assert-WowInputs {
 $current=& $Dart scripts/release_admission.dart --check-signing $signingRoot "$before/index.json"
 if($LASTEXITCODE -or !$current -or $current -cne $approvedInputs){throw 'Changed or unapproved signing inputs'}
}
function Test-WowCatalog([string]$Location,[string[]]$Options) {
 & $Dart scripts/verify_repository.dart $Location @Options
 if($LASTEXITCODE){throw 'Catalog verification failed'}
}
function Get-WowHead {
 $head=git -C $Distribution rev-parse HEAD
 if($LASTEXITCODE -or $head -cnotmatch '^[0-9a-f]{40}$'){throw 'Unknown distribution revision'}
 return $head
}
function Assert-WowRemote([string]$Parent) {
 $remote=@(git -C $Distribution remote get-url --push --all origin)
 if($LASTEXITCODE -or $remote.Count -ne 1 -or $remote[0] -cnotin @('https://github.com/MUSH2077/wowgallery-plugin-repo.git','git@github.com:MUSH2077/wowgallery-plugin-repo.git')){throw 'Unexpected publishing target'}
 $branch=git -C $Distribution branch --show-current
 if($LASTEXITCODE -or $branch -cne 'main'){throw 'Wrong distribution branch'}
 $tip=git -c http.followRedirects=false -C $Distribution ls-remote --refs $remote[0] refs/heads/main
 if($LASTEXITCODE -or $tip -cne "$Parent`trefs/heads/main"){throw 'Distribution moved'}
 return $remote[0]
}
function Send-WowCommit([string]$Message,[string]$Parent,[hashtable]$Allowed) {
 if((Get-WowHead) -cne $Parent){throw 'Local destination moved'}
 git -C $Distribution commit -m $Message | Out-Host
 if($LASTEXITCODE){throw 'Commit failed'}
 $commit=Get-WowHead
 $parents=git -C $Distribution show -s --format=%P $commit
 if($LASTEXITCODE -or $parents -cne $Parent){throw 'Unexpected history'}
 $files=@(git -C $Distribution diff --no-renames --name-only $Parent $commit)
 if($LASTEXITCODE -or !$files.Count -or (Compare-Object -CaseSensitive $files @($Allowed.Keys))){throw 'Unexpected files'}
 foreach($name in $files){
   $path=Join-Path $Distribution $name
   $oid=git -C $Distribution hash-object --no-filters -- $name
   if($LASTEXITCODE -or (Get-FileHash -LiteralPath $path).Hash -ne $Allowed[$name]){throw 'Changed output'}
   $row=git -C $Distribution ls-tree $commit -- $name
   if($LASTEXITCODE -or $row -cne "100644 blob $oid`t$name"){throw 'Changed Git blob'}
 }
 $url=Assert-WowRemote $Parent
 Assert-WowInputs
 $hooks=New-WowPushGuard $Distribution $commit $Parent $plan.request.review.until
 try {
   $null=Invoke-DeliveryGate publish-sites check $Review $ConfirmRequest $gateInputs
   git -c "core.hooksPath=$hooks" -c push.followTags=false -c http.followRedirects=false -C $Distribution push $url ("${commit}:refs/heads/main") | Out-Host
   if($LASTEXITCODE){throw 'Publish stopped. Reconcile with main before retrying.'}
 } finally {
   [IO.File]::Delete((Join-Path $hooks 'pre-push'))
   [IO.Directory]::Delete($hooks)
 }
 $null=Assert-WowRemote $commit
 return $commit
}
$stagePath=[IO.Path]::GetFullPath($Stage)
$distPath=[IO.Path]::GetFullPath($Distribution).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if($stagePath.StartsWith($distPath,[StringComparison]::OrdinalIgnoreCase)){throw 'Stage cannot be inside the distribution'}
$before="$Stage.before"
$inputs="$Stage.inputs"
if($Publish -or $ConfirmRequest){
  foreach($item in $Stage,$before,$inputs){
    if(!(Test-Path -LiteralPath $item -PathType Container)){throw 'Prepare the frozen working set first'}
  }
}else{
  foreach($item in $Stage,$before,$inputs){
    if(Test-Path -LiteralPath $item){throw 'Choose fresh staging paths'}
  }
}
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
if(!$Publish -and !$ConfirmRequest) {
 & $Dart scripts/release_admission.dart --stage-release $inputs "$Distribution/index.json"
 if($LASTEXITCODE){throw 'Check source and distribution decisions with --plan.'}
 Copy-WowPredecessor $before
 Copy-WowPredecessor $Stage
}
if((Get-FileHash -LiteralPath "$before/index.json").Hash -ne $ExpectedIndex){throw 'Changed frozen predecessor'}
Test-WowCatalog $before @()
$signingRoot="$inputs/signing/plugins"
$approvedInputs=& $Dart scripts/release_admission.dart --check-signing $signingRoot "$before/index.json"
if($LASTEXITCODE -or $approvedInputs -cnotmatch '^[a-f0-9]{64}$'){throw 'Distribution admission failed'}
if(!$Publish){
 if((Get-FileHash -LiteralPath "$Stage/index.json").Hash -ne $ExpectedIndex){throw 'Signing stage already changed'}
 & ./scripts/distribution/sign_catalog.ps1 -Role sites -Source $signingRoot -Output $Stage -Dart $Dart -Packages .dart_tool/package_config.json -Review $Review -ConfirmRequest $ConfirmRequest
 if(!$ConfirmRequest){return}
}
Assert-WowInputs
Test-WowCatalog $Stage @('--source-root',$signingRoot)
$old=(Get-Content -Raw "$Distribution/index.json"|ConvertFrom-Json).payload | ConvertFrom-Json
$new=(Get-Content -Raw "$Stage/index.json"|ConvertFrom-Json).payload | ConvertFrom-Json
if($new.generation -ne ($old.generation+1)){throw 'Unexpected generation'}
$changed=@($new.plugins|Where-Object {$_.sha256 -notin $old.plugins.sha256})
Write-Output "Changed packages: $($changed.id -join ', ')"
& $Dart scripts/catalog_transition.dart --verify-upgrade $Distribution $signingRoot $Stage
if($LASTEXITCODE){throw 'Continuity check failed'}
if(!$Publish){Write-Output 'Local signing complete. Distribution unchanged.';return}
if(!$changed.Count){throw 'Nothing to publish'}
# A prior signing decision never grants permission to send the result.
& $Dart scripts/plugin_release_lock.dart --source-root $signingRoot --distribution $Stage
if($LASTEXITCODE){throw 'Signed candidate differs from reviewed source lock'}
$parent=Get-WowHead
$gateInputs=@('--source',$signingRoot,'--previous',$before,'--index',"$Stage/index.json",'--parent',$parent)
$plan=Invoke-DeliveryGate publish-sites plan $Review '' $gateInputs
if($plan.request.inputs.signingSha256 -cne $approvedInputs){throw 'Wrong projection'}
if(!$ConfirmRequest){$plan|ConvertTo-Json -Depth 10;return}
if($plan.requestSha256 -cne $ConfirmRequest){throw 'Unconfirmed candidate'}
if((Get-WowHead) -cne $parent){throw 'Changed initial parent'}
$null=Assert-WowRemote $parent
Test-WowCatalog $Distribution @('--remote')
Assert-WowBaseline
Assert-WowInputs
$null=Invoke-DeliveryGate publish-sites claim $Review $ConfirmRequest $gateInputs
$allowed=@{}
foreach($item in $changed) {
 $target="$Distribution/$($item.url)"
 if(Test-Path -LiteralPath $target){
   if((Get-FileHash $target).Hash -ne $item.sha256){throw 'Refusing to replace immutable package'}
 }else{
   Copy-Item -LiteralPath "$Stage/$($item.url)" -Destination $target
   $allowed[$item.url]=$item.sha256
 }
 git -C $Distribution add -- $item.url
 if($LASTEXITCODE){throw 'Cannot stage package'}
}
git -C $Distribution diff --cached --quiet
if($LASTEXITCODE -eq 1){$parent=Send-WowCommit "Publish packages from $revision" $parent $allowed}elseif($LASTEXITCODE){throw 'Cannot inspect packages'}
# A missed CDN readback leaves the previous index active. Keep all old packages.
Assert-WowInputs
Test-WowCatalog $Stage @('--source-root',$signingRoot,'--remote','--packages-only')
Assert-WowBaseline
Test-WowCatalog $Distribution @('--remote')
if((Get-WowHead) -cne $parent){throw 'Unexpected package commit'}
$null=Assert-WowRemote $parent
Assert-WowInputs
$null=Invoke-DeliveryGate publish-sites check $Review $ConfirmRequest $gateInputs
Copy-Item "$Stage/index.json" "$Distribution/index.json" -Force
git -C $Distribution add -- index.json
if($LASTEXITCODE){throw 'Cannot stage index'}
$activated=Send-WowCommit "Activate generation $($new.generation) from $revision" $parent @{'index.json'=$plan.request.inputs.indexSha256}
Test-WowCatalog $Distribution @('--remote','--source-root',$signingRoot)
if((Get-WowHead) -cne $activated){throw 'Changed activation commit'}
$null=Assert-WowRemote $activated
Invoke-DeliveryGate publish-sites finish $Review $ConfirmRequest @('--output',"$Distribution/index.json")
