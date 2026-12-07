param([Parameter(Mandatory=$true)][string]$SystemPath)
$ErrorActionPreference='Stop'
$releaseRoot=$PSScriptRoot
$manifest=Get-Content -LiteralPath (Join-Path $releaseRoot 'release-v2.json') -Raw | ConvertFrom-Json
$families=$manifest.packageFamilies.PSObject.Properties
$version=[int]$manifest.version
$target=(Resolve-Path -LiteralPath $SystemPath).Path
if(!(Test-Path -LiteralPath $target -PathType Container)){throw 'SystemPath must be an existing System directory.'}

function File-Hash([string]$path){
    $stream=[IO.File]::OpenRead($path)
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','').ToLower()}
    finally{$sha.Dispose();$stream.Dispose()}
}

function Rewrite-References([string]$line){
    foreach($family in $families){
        $old=[regex]::Escape($family.Name)
        $new=[string]$family.Value
        $line=[regex]::Replace($line,'(?i)(?<![\w.])'+$old+'(?:_v\d+)?(?=\.(?!(?:ini|u|ucl|int|utx|uax|uz2)\b)[A-Za-z_])',$new)
        $line=[regex]::Replace($line,'(?i)^(\s*[+-]?(?:ServerPackages|EditPackages)\s*=\s*)'+$old+'(?:_v\d+)?\s*$',('$1'+$new))
    }
    return $line
}
function Read-Sections([string]$text){
    $items=New-Object 'System.Collections.Generic.List[object]'
    $section=[pscustomobject]@{Name='';Lines=(New-Object 'System.Collections.Generic.List[string]')}
    $items.Add($section)
    foreach($line in [regex]::Split($text,'\r?\n')){
        if($line -match '^\s*\[([^\]]+)\]\s*$'){
            $section=[pscustomobject]@{Name=$Matches[1];Lines=(New-Object 'System.Collections.Generic.List[string]')}
            $items.Add($section)
        }else{$section.Lines.Add($line)}
    }
    return ,$items
}
function Render-Sections($sections){
    $lines=New-Object 'System.Collections.Generic.List[string]'
    foreach($section in $sections){
        if($section.Name -ne ''){$lines.Add('['+$section.Name+']')}
        foreach($line in $section.Lines){$lines.Add($line)}
    }
    return (($lines -join "`r`n").TrimEnd()+"`r`n")
}
function Merge-Missing($section,$source){
    $existing=@{}
    foreach($line in $section.Lines){if($line -match '^\s*([^;#=][^=]*?)\s*='){$existing[$Matches[1].Trim()]=1}}
    foreach($line in $source.Lines){
        if($line -match '^\s*([^;#=][^=]*?)\s*=' -and !$existing.ContainsKey($Matches[1].Trim())){
            $section.Lines.Add((Rewrite-References $line))
        }
    }
}
function File-Encoding([string]$path){
    if(Test-Path -LiteralPath $path){
        $bytes=[IO.File]::ReadAllBytes($path)
        if($bytes.Length -ge 2 -and $bytes[0] -eq 255 -and $bytes[1] -eq 254){return [Text.Encoding]::Unicode}
        if($bytes.Length -ge 2 -and $bytes[0] -eq 254 -and $bytes[1] -eq 255){return [Text.Encoding]::BigEndianUnicode}
        if($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191){return (New-Object Text.UTF8Encoding($true))}
    }
    return [Text.Encoding]::GetEncoding(1252)
}

# Validate the payload and all existing same-version binaries before any writes.
foreach($file in $manifest.files){
    $source=Join-Path $releaseRoot $file.path
    if((File-Hash $source) -ne $file.sha256){throw ('Release hash mismatch: '+$file.path)}
    if($file.path -match '^System/([^/]+)$'){
        $installed=Join-Path $target $Matches[1]
        if((Test-Path -LiteralPath $installed) -and (File-Hash $installed) -ne $file.sha256){
            throw ('Different bytes already installed under this versioned name: '+$Matches[1]+'. Use a new release version.')
        }
    }
}

$iniNames=@{}
Get-ChildItem -LiteralPath $target -Filter '*.ini' -File | ForEach-Object {$iniNames[$_.Name]=1}
foreach($name in $manifest.configFiles){$iniNames[[string]$name]=1}
$changed=0
foreach($name in $iniNames.Keys){
    $path=Join-Path $target $name
    $encoding=File-Encoding $path
    $original=''
    if(Test-Path -LiteralPath $path){$original=[IO.File]::ReadAllText($path,$encoding)}
    $sections=Read-Sections $original
    $candidates=@{}
    $current=@{}
    foreach($section in $sections){
        $isMod=$false
        foreach($family in $families){
            if($section.Name -match ('(?i)^'+[regex]::Escape($family.Name)+'(?:_v(\d+))?\.(.+)$')){
                $isMod=$true
                $sourceVersion=0
                if($Matches[1] -ne ''){$sourceVersion=[int]$Matches[1]}
                $destination=[string]$family.Value+'.'+$Matches[2]
                if($section.Name -ieq $destination){$current[$destination]=$section}
                elseif($sourceVersion -lt $version -and (!$candidates.ContainsKey($destination) -or $sourceVersion -gt $candidates[$destination].Version)){
                    $candidates[$destination]=[pscustomobject]@{Version=$sourceVersion;Section=$section}
                }
                break
            }
        }
        # Old mod sections remain intact for rollback. Active engine/server URLs
        # and package registrations are updated to the new qualified names.
        if(!$isMod -or $current.ContainsKey($section.Name)){
            for($i=0;$i -lt $section.Lines.Count;$i++){$section.Lines[$i]=Rewrite-References $section.Lines[$i]}
        }
    }
    foreach($destination in $candidates.Keys){
        if(!$current.ContainsKey($destination)){
            $new=[pscustomobject]@{Name=$destination;Lines=(New-Object 'System.Collections.Generic.List[string]')}
            foreach($line in $candidates[$destination].Section.Lines){$new.Lines.Add((Rewrite-References $line))}
            $sections.Add($new);$current[$destination]=$new
        }else{Merge-Missing $current[$destination] $candidates[$destination].Section}
    }
    $defaults=Join-Path (Join-Path $releaseRoot 'Config') $name
    if(Test-Path -LiteralPath $defaults){
        foreach($section in (Read-Sections ([IO.File]::ReadAllText($defaults,[Text.Encoding]::GetEncoding(1252))))){
            if($section.Name -eq ''){continue}
            if(!$current.ContainsKey($section.Name)){
                $new=[pscustomobject]@{Name=$section.Name;Lines=(New-Object 'System.Collections.Generic.List[string]')}
                $sections.Add($new);$current[$section.Name]=$new
            }
            Merge-Missing $current[$section.Name] $section
        }
    }
    $updated=Render-Sections $sections
    if($updated -ne (Render-Sections (Read-Sections $original))){
        if(Test-Path -LiteralPath $path){
            $backup=$path+'.pre-'+$manifest.project+'-v'+$version+'-'+[Guid]::NewGuid().ToString('N')+'.bak'
            Copy-Item -LiteralPath $path -Destination $backup
        }
        [IO.File]::WriteAllText($path,$updated,$encoding)
        $changed++
    }
}
foreach($file in $manifest.files){
    if($file.path -match '^System/([^/]+)$'){
        Copy-Item -LiteralPath (Join-Path $releaseRoot $file.path) -Destination (Join-Path $target $Matches[1]) -Force
    }
}
Write-Output ('Installed '+$manifest.project+' v'+$manifest.version+'; migrated '+$changed+' INI file(s). Existing current-version values retained.')
