param([Parameter(Mandatory=$true)][string]$SystemPath)
$ErrorActionPreference='Stop'
$releaseRoot=$PSScriptRoot
$manifest=Get-Content -LiteralPath (Join-Path $releaseRoot 'release-v3.json') -Raw | ConvertFrom-Json
$familyMap=@{}
foreach($family in $manifest.packageFamilies.PSObject.Properties){$familyMap[$family.Name]=[string]$family.Value}
$version=[int]$manifest.version
$target=(Resolve-Path -LiteralPath $SystemPath).Path
if(!(Test-Path -LiteralPath $target -PathType Container)){throw 'SystemPath must be an existing System directory.'}

function File-Hash([string]$path){
    $stream=[IO.File]::OpenRead($path)
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','').ToLower()}
    finally{$sha.Dispose();$stream.Dispose()}
}

function Asset-Destination([string]$relative){
    if($relative -notmatch '^(System|Textures|StaticMeshes|Sounds|Animations)/([A-Za-z_][A-Za-z0-9_]*\.(?:u|ucl|int|utx|usx|uax|ukx))$'){return $null}
    $folder=$Matches[1];$filename=$Matches[2]
    if($folder -eq 'System'){return (Join-Path $target $filename)}
    return (Join-Path (Join-Path (Split-Path -Parent $target) $folder) $filename)
}

function Rewrite-References([string]$line){
    foreach($family in $families){
        $old=[regex]::Escape($family.Name)
        $new=[string]$family.Value
        $line=[regex]::Replace($line,'(?i)(?<![\w.])'+$old+'(?:_v\d+(?:_r\d+)?)?(?=\.(?!(?:ini|u|ucl|int|utx|uax|uz2)\b)[A-Za-z_])',$new)
        $line=[regex]::Replace($line,'(?i)^(\s*[+-]?(?:ServerPackages|EditPackages)\s*=\s*)'+$old+'(?:_v\d+(?:_r\d+)?)?\s*$',('$1'+$new))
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

# WSUT is optional. Upgrade its settings only when the required upstream package
# is installed. Refuse active old references before editing anything if missing.
foreach($dependency in $manifest.dependencies){
    $package=[string]$dependency.package
    $family=[string]$dependency.iniFamily
    if(Test-Path -LiteralPath (Join-Path $target ($package+'.u'))){
        if($dependency.sha256 -and (File-Hash (Join-Path $target ($package+'.u'))) -ne $dependency.sha256){
            throw ('Installed '+$package+'.u differs from the official build dependency. Install the matching upstream release from '+$dependency.url+'. No INIs have been changed.')
        }
        $familyMap[$family]=$package
    }else{
        foreach($ini in (Get-ChildItem -LiteralPath $target -Filter '*.ini' -File)){
            $isOldDependencySection=$false
            $contents=[IO.File]::ReadAllText($ini.FullName,(File-Encoding $ini.FullName))
            foreach($line in [regex]::Split($contents,'\r?\n')){
                if($line -match '^\s*\[([^\]]+)\]'){
                    $isOldDependencySection=$Matches[1] -match ('(?i)^'+[regex]::Escape($family)+'(?:_v\d+)?\.')
                    continue
                }
                if($isOldDependencySection -or $line -match '^\s*[;#]'){continue}
                if($line -match ('(?i)(?<![\w.])'+[regex]::Escape($family)+'(?:_v\d+)?\.\w|^\s*ServerPackages\s*=\s*'+[regex]::Escape($family)+'(?:_v\d+)?\s*$')){
                    throw ('Active WSUT references found in '+$ini.Name+'. Install '+$package+'.u first from '+$dependency.url+', then rerun this installer. No INIs have been changed.')
                }
            }
        }
    }
}
$families=([pscustomobject]$familyMap).PSObject.Properties

# Validate the payload and all existing same-version binaries before any writes.
foreach($file in $manifest.files){
    $source=Join-Path $releaseRoot $file.path
    if((File-Hash $source) -ne $file.sha256){throw ('Release hash mismatch: '+$file.path)}
    $installed=Asset-Destination ([string]$file.path)
    if($installed){
        if((Test-Path -LiteralPath $installed) -and (File-Hash $installed) -ne $file.sha256){
            throw ('Different bytes already installed under this versioned name: '+$file.path+'. Use a new release version.')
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
            if($section.Name -match ('(?i)^'+[regex]::Escape($family.Name)+'(?:_v(\d+)(?:_r(\d+))?)?\.(.+)$')){
                $isMod=$true
                $sourceVersion=0
                if($Matches[1] -ne ''){$sourceVersion=[int]$Matches[1]*1000000}
                if($Matches[2] -ne ''){$sourceVersion += [int]$Matches[2]}
                $destination=[string]$family.Value+'.'+$Matches[3]
                $targetVersion=$version*1000000
                if([string]$family.Value -match '(?i)_v(\d+)(?:_r(\d+))?$'){
                    $targetVersion=[int]$Matches[1]*1000000
                    if($Matches[2] -ne ''){$targetVersion += [int]$Matches[2]}
                }
                if($section.Name -ieq $destination){$current[$destination]=$section}
                elseif($sourceVersion -lt $targetVersion -and (!$candidates.ContainsKey($destination) -or $sourceVersion -gt $candidates[$destination].Version)){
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
        # Update explicitly changed release defaults only while migrating an
        # older section. Keep old sections and current-version edits intact.
        $candidate=$candidates[$destination].Section
        $migrationSource=[pscustomobject]@{Name=$candidate.Name;Lines=(New-Object 'System.Collections.Generic.List[string]')}
        foreach($line in $candidate.Lines){$migrationSource.Lines.Add($line)}
        foreach($rule in $manifest.defaultValueMigrations){
            if($candidate.Name -match ('(?i)^'+[regex]::Escape([string]$rule.sectionFamily)+'(?:_v\d+(?:_r\d+)?)?\.'+[regex]::Escape([string]$rule.className)+'$')){
                for($i=0;$i -lt $migrationSource.Lines.Count;$i++){
                    if($migrationSource.Lines[$i] -match ('(?i)^\s*'+[regex]::Escape([string]$rule.key)+'\s*=\s*([-+0-9.]+)\s*$')){
                        if([double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture) -eq [double]::Parse([string]$rule.oldValue,[Globalization.CultureInfo]::InvariantCulture)){
                            $migrationSource.Lines[$i]=[string]$rule.key+'='+[string]$rule.newValue
                        }
                    }
                }
            }
        }
        if(!$current.ContainsKey($destination)){
            $new=[pscustomobject]@{Name=$destination;Lines=(New-Object 'System.Collections.Generic.List[string]')}
            foreach($line in $migrationSource.Lines){$new.Lines.Add((Rewrite-References $line))}
            $sections.Add($new);$current[$destination]=$new
        }else{Merge-Missing $current[$destination] $migrationSource}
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
    $installed=Asset-Destination ([string]$file.path)
    if($installed){
        [IO.Directory]::CreateDirectory((Split-Path -Parent $installed)) | Out-Null
        Copy-Item -LiteralPath (Join-Path $releaseRoot $file.path) -Destination $installed -Force
    }
}
Write-Output ('Installed '+$manifest.project+' v'+$manifest.version+'; migrated '+$changed+' INI file(s). Existing current-version values retained.')
