# Only for an isolated checkout. Preserve existing hooks by refusing conflicts.
function New-WowPushGuard {
  param(
    [Parameter(Mandatory)][string]$Checkout,
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{40}$')][string]$Commit,
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{40}$')][string]$Parent,
    [Parameter(Mandatory)][DateTimeOffset]$Until
  )
  $configured=git -C $Checkout config --get core.hooksPath
  if($LASTEXITCODE -ne 1 -or $configured){throw 'Use an isolated distribution checkout without custom hooks'}
  $existing=git -C $Checkout rev-parse --path-format=absolute --git-path hooks/pre-push
  if($LASTEXITCODE -or (Test-Path -LiteralPath $existing)){throw 'Cannot replace a pre-push hook'}
  $actual=git -C $Checkout show -s --format=%P $Commit
  if($LASTEXITCODE -or $actual -cne $Parent){throw 'Expected a single fast-forward step'}
  $deadline=$Until.ToUnixTimeSeconds()
  # Check the advertised parent in the push itself, including branch deletion.
  $script=@'
#!/bin/sh
now=$(date -u +%s) || exit 1
[ "$now" -lt "DEADLINE" ] || exit 1
read -r src new ref old || exit 1
[ "$new" = "COMMIT" ] && [ "$ref" = "refs/heads/main" ] && [ "$old" = "PARENT" ] || exit 1
if read -r extra; then exit 1; fi
exit 0
'@
  $dir=[IO.Directory]::CreateTempSubdirectory('wow-push-').FullName
  $file=Join-Path $dir 'pre-push'
  try {
    $text=$script.Replace("DEADLINE","$deadline").Replace("COMMIT",$Commit).Replace("PARENT",$Parent)
    [IO.File]::WriteAllText($file,($text.Replace("`r","")+"`n"),[Text.UTF8Encoding]::new($false))
    if(!$IsWindows){
      & chmod 700 $file
      if($LASTEXITCODE){throw 'Cannot enable pre-push verification'}
    }
    return $dir
  } catch {
    [IO.File]::Delete($file)
    [IO.Directory]::Delete($dir)
    throw
  }
}
