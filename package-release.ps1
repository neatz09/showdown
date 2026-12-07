param(
    [ValidateSet('stage','build','package')][string]$Action='package',
    [Parameter(Mandatory=$true)][string]$StageRoot,
    [string]$BaseIni,
    [string]$ReleaseDate
)
$ErrorActionPreference='Stop'
$workspace=Split-Path -Parent $PSScriptRoot
$python=Join-Path $workspace '.venv\Scripts\python.exe'
$pipeline=Join-Path $workspace 'ReleaseTools\release_pipeline.py'
$arguments=@($pipeline,$Action,'--stage',$StageRoot)
if($Action -eq 'stage'){
    if(!$BaseIni -or !$ReleaseDate){throw 'stage requires -BaseIni and -ReleaseDate.'}
    $arguments+=@('--project',$PSScriptRoot,'--base-ini',$BaseIni,'--date',$ReleaseDate)
}
& $python @arguments
if($LASTEXITCODE -ne 0){throw 'Versioned release pipeline failed. No legacy package should be shipped.'}