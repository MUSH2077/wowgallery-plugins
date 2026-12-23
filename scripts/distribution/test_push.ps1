# Disposable repositories and file transport only. No team credentials or network.
$ErrorActionPreference='Stop'
$savedProtocol=$env:GIT_ALLOW_PROTOCOL
$savedSystem=$env:GIT_CONFIG_NOSYSTEM
$savedGlobal=$env:GIT_CONFIG_GLOBAL
. "$PSScriptRoot/push_guard.ps1"
$root=[IO.Directory]::CreateTempSubdirectory('catalog-guard-test-').FullName
$work=Join-Path $root 'work'
function Invoke-LocalGit {
  $result=git -C $work -c user.name=Fixture -c user.email=fixture@example.invalid @args
  if($LASTEXITCODE){throw 'Fixture failed'}
  return $result
}
try {
  $env:GIT_ALLOW_PROTOCOL='file'
  $env:GIT_CONFIG_NOSYSTEM='1'
  $env:GIT_CONFIG_GLOBAL=if($IsWindows){'NUL'}else{'/dev/null'}
  [void][IO.Directory]::CreateDirectory($work)
  Invoke-LocalGit init --quiet --initial-branch=main
  Invoke-LocalGit commit --quiet --allow-empty -m base
  $start=Invoke-LocalGit rev-parse HEAD
  Invoke-LocalGit commit --quiet --allow-empty -m package
  $package=Invoke-LocalGit rev-parse HEAD
  Invoke-LocalGit commit --quiet --allow-empty -m index
  $index=Invoke-LocalGit rev-parse HEAD
  foreach($scenario in 'missing','expired','advanced','ok'){
    $remote=Join-Path $root $scenario
    Invoke-LocalGit init --quiet --bare --initial-branch=main $remote
    $old=if($scenario -eq 'missing'){$null}elseif($scenario -eq 'advanced'){$index}else{$start}
    if($old){Invoke-LocalGit push --quiet $remote ("${old}:refs/heads/main")}
    $until=[DateTimeOffset]::UtcNow.AddMinutes($(if($scenario -eq 'expired'){-2}else{10}))
    $hooks=New-WowPushGuard $work $package $start $until
    try {
      git -C $work -c "core.hooksPath=$hooks" push --quiet $remote ("${package}:refs/heads/main") 2>$null
      if(($LASTEXITCODE -eq 0) -ne ($scenario -eq 'ok')){throw "Wrong push result for $scenario"}
      $expected=if($scenario -eq 'ok'){$package}else{$old}
      $tip=Invoke-LocalGit ls-remote --refs $remote refs/heads/main
      if(($expected -and $tip -cne "$expected`trefs/heads/main") -or (!$expected -and $tip)){throw 'Unexpected remote change'}
      Write-Output "Verified $scenario"
    } finally {
      [IO.File]::Delete((Join-Path $hooks 'pre-push'))
      [IO.Directory]::Delete($hooks)
    }
  }
} finally {
  $env:GIT_ALLOW_PROTOCOL=$savedProtocol
  $env:GIT_CONFIG_NOSYSTEM=$savedSystem
  $env:GIT_CONFIG_GLOBAL=$savedGlobal
  # This randomly created fixture contains only test objects.
  $full=[IO.Path]::GetFullPath($root)
  if((Split-Path $full -Leaf) -like 'catalog-guard-test-*' -and
     [IO.Path]::GetFullPath((Split-Path $full -Parent)).TrimEnd('/','\') -eq [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('/','\')){
    Remove-Item -LiteralPath $full -Recurse -Force
  }
}
