param(
    [Parameter(Mandatory=$true)][string]$RuntimeSystem,
    [Parameter(Mandatory=$true)][string]$CompiledSource,
    [Parameter(Mandatory=$true)][ValidatePattern('^\d{4}-\d{2}-\d{2}$')][string]$ReleaseDate
)

$ErrorActionPreference='Stop'
$projectRoot=$PSScriptRoot
$version=(Get-Content -LiteralPath (Join-Path $projectRoot 'VERSION') -Raw).Trim()
if($version -notmatch '^[1-9][0-9]*$'){throw 'VERSION must be a positive whole number.'}
$game=Get-Content -LiteralPath (Join-Path $projectRoot 'Classes\ShowdownGame.uc') -Raw
$localization=Get-Content -LiteralPath (Join-Path $projectRoot 'showdown.int') -Raw
if(!$game.Contains('const ReleaseVersion = "'+$version+'";') -or
   !$game.Contains('GameName="Showdown v'+$version+'"') -or
   !$localization.Contains('GameName="Showdown v'+$version+'"') -or
   !$localization.Contains('DM|Showdown v'+$version+'|')){
    throw 'VERSION, ReleaseVersion, GameName and showdown.int disagree. Synchronize them and rebuild first.'
}
$runtimeRoot=(Resolve-Path -LiteralPath $RuntimeSystem).Path
$compiledRoot=(Resolve-Path -LiteralPath $CompiledSource).Path
$sources=@(Get-ChildItem -LiteralPath (Join-Path $projectRoot 'Classes') -Filter '*.uc' -File)
$builtSources=@(Get-ChildItem -LiteralPath $compiledRoot -Filter '*.uc' -File)
if($sources.Count -ne $builtSources.Count){throw 'Compiled source count differs from current source.'}
foreach($source in $sources){
    $built=Join-Path $compiledRoot $source.Name
    if(!(Test-Path -LiteralPath $built) -or
       (Get-FileHash -LiteralPath $source.FullName).Hash -ne (Get-FileHash -LiteralPath $built).Hash){
        throw ('Rebuild required: source mismatch in '+$source.Name)
    }
}
foreach($file in @('showdown.u','showdown.ucl')){
    if(!(Test-Path -LiteralPath (Join-Path $runtimeRoot $file))){throw ('Missing compiled output: '+$file)}
}
$releaseRoot=Join-Path $projectRoot ('Releases\v'+$version)
$archive=Join-Path $projectRoot ('Releases\Showdown-v'+$version+'.zip')
if((Test-Path -LiteralPath $releaseRoot) -or (Test-Path -LiteralPath $archive)){
    throw 'This numbered release already exists. Existing releases are immutable; use the next version.'
}
New-Item -ItemType Directory -Path (Join-Path $releaseRoot 'System'),(Join-Path $releaseRoot 'showdown\Classes') -Force | Out-Null
foreach($file in @('showdown.u','showdown.ucl')){
    Copy-Item -LiteralPath (Join-Path $runtimeRoot $file) -Destination (Join-Path $releaseRoot 'System')
}
foreach($file in @('showdown.int','showdown.ini')){
    Copy-Item -LiteralPath (Join-Path $projectRoot $file) -Destination (Join-Path $releaseRoot 'System')
}
foreach($source in $sources){Copy-Item -LiteralPath $source.FullName -Destination (Join-Path $releaseRoot 'showdown\Classes')}
foreach($file in @('ShowdownBuild.ini','package-release.ps1')){
    Copy-Item -LiteralPath (Join-Path $projectRoot $file) -Destination (Join-Path $releaseRoot 'showdown')
}
foreach($file in @('VERSION','README.md','CHANGELOG.md','VERSIONING.md','RELIABILITY-20261017.md','AUDIT-20261017.md','CHECKPOINT.md')){
    Copy-Item -LiteralPath (Join-Path $projectRoot $file) -Destination $releaseRoot
}
$files=@(Get-ChildItem -LiteralPath $releaseRoot -Recurse -File | ForEach-Object {
    [pscustomobject]@{path=$_.FullName.Substring($releaseRoot.Length+1).Replace('\','/');bytes=$_.Length;sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLower()}
})
[pscustomobject]@{project='Showdown';version=$version;releaseDate=$ReleaseDate;gameClass='showdown.ShowdownGame';classes=$sources.Count;files=$files} |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $releaseRoot 'release.json') -Encoding ASCII
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::Open($archive,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach($file in Get-ChildItem -LiteralPath $releaseRoot -File -Recurse){
        $entryName=$file.FullName.Substring($releaseRoot.Length+1).Replace('\','/')
        $entry=$zip.CreateEntry($entryName,[IO.Compression.CompressionLevel]::Optimal)
        $inputStream=[IO.File]::OpenRead($file.FullName)
        $outputStream=$entry.Open()
        try {$inputStream.CopyTo($outputStream)}
        finally {$outputStream.Dispose();$inputStream.Dispose()}
    }
}
finally {$zip.Dispose()}
Write-Output ('Created '+$archive)
