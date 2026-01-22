<#
compatible with powershell 5 (legacy powershell)

usage examples:
.\renamer.ps1 -Directory "C:\folder\my-personal-stuff" -StartNumber 4 -EndNumber 11 -Filter "*.png" 

simplified version:
.\renamer.ps1 "C:\folder\my-personal-stuff" 4 11 "*.png"

preview version, when you want to preview the command before executing it:
.\renamer.ps1 -Directory "C:\folder\my-personal-stuff" -StartNumber 4 -EndNumber 11 -Filter "*.png" -WhatIf
#>

[CmdletBinding(SupportsShouldProcess=$true)]
param (
    [Parameter(Mandatory=$true, Position=0)]
    [string]$Directory,

    [Parameter(Mandatory=$true, Position=1)]
    [int]$StartNumber,

    [Parameter(Mandatory=$true, Position=2)]
    [int]$EndNumber,

    [Parameter(Mandatory=$false, Position=3)]
    [string]$Filter = "*"   # e.g. "*.txt", "*.png", "*"
)

# --- Validations ---
if (!(Test-Path -Path $Directory)) {
    Write-Error "Directory does not exist: $Directory"
    exit 1
}

if ($EndNumber -lt $StartNumber) {
    Write-Error "EndNumber must be greater than or equal to StartNumber."
    exit 1
}

# Get files and parse trailing numbers from basename
$allFiles = Get-ChildItem -Path $Directory -Filter $Filter -File

$numberedFiles = @()
foreach ($f in $allFiles) {
    $base = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    if ($base -match '^(.*?)(\d+)$') {
        $prefix = $matches[1]
        $numStr = $matches[2]
        $num = [int]$numStr
        $obj = New-Object PSObject -Property @{
            FileInfo   = $f
            Prefix     = $prefix
            Number     = $num
            NumberStr  = $numStr
        }
        $numberedFiles += $obj
    }
}

if ($numberedFiles.Count -eq 0) {
    Write-Host "No files with trailing numbers found matching filter '$Filter' in $Directory."
    exit 0
}

# Select only those inside the requested numeric range
$selected = $numberedFiles | Where-Object { $_.Number -ge $StartNumber -and $_.Number -le $EndNumber } | Sort-Object Number

if ($selected.Count -eq 0) {
    Write-Host "No numbered files in the range $StartNumber..$EndNumber."
    exit 0
}

# Prepare set of selected full paths for conflict checks
$selectedPaths = @{}
foreach ($s in $selected) { $selectedPaths[$s.FileInfo.FullName] = $true }

# Target mapping: shift so the first selected number becomes (StartNumber - 1)
$targetStart = $StartNumber - 1

$desiredTargets = @()
for ($i = 0; $i -lt $selected.Count; $i++) {
    $item = $selected[$i]
    $targetNum = $targetStart + $i
    $pad = $item.NumberStr.Length
    $newBase = "{0}{1}" -f $item.Prefix, ($targetNum.ToString().PadLeft($pad,'0'))
    $newName = "$newBase$($item.FileInfo.Extension)"
    $obj = New-Object PSObject -Property @{
        Source = $item.FileInfo
        TargetName = $newName
        TargetNumber = $targetNum
        Prefix = $item.Prefix
        Pad = $pad
    }
    $desiredTargets += $obj
}

# Conflict detection: if any desired target filename already exists and is NOT one of the selected source files -> abort
foreach ($dt in $desiredTargets) {
    $fullTargetPath = Join-Path $Directory $dt.TargetName
    if (Test-Path -LiteralPath $fullTargetPath) {
        # if the existing file is one of the selected source files, that's okay
        if (-not $selectedPaths.ContainsKey((Get-Item -LiteralPath $fullTargetPath).FullName)) {
            Write-Error "Target filename conflict: '$($dt.TargetName)' already exists in the directory and is not part of the selected set. Aborting to avoid overwrite."
            exit 1
        }
    }
}

# Two-pass rename to avoid collisions: first rename each source to a temp name, then to the final desired target
$tempMap = @()
foreach ($dt in $desiredTargets) {
    $src = $dt.Source
    $guid = [guid]::NewGuid().ToString("N")
    $tempName = "__tmp_$guid$($src.Extension)"
    $tempFull = Join-Path $Directory $tempName

    $action = "Rename '$($src.Name)' -> temp '$tempName'"
    if ($PSCmdlet.ShouldProcess($src.FullName, $action)) {
        Rename-Item -LiteralPath $src.FullName -NewName $tempName
        $mapObj = New-Object PSObject -Property @{
            TempPath = $tempFull
            FinalName = $dt.TargetName
        }
        $tempMap += $mapObj
    } else {
        Write-Host "Skipped (ShouldProcess returned false): $action"
        exit 0
    }
}

# Second pass: temp -> final
foreach ($m in $tempMap) {
    $finalFull = Join-Path $Directory $m.FinalName
    $action = "Rename temp '$(Split-Path -Leaf $m.TempPath)' -> '$($m.FinalName)'"
    if ($PSCmdlet.ShouldProcess($m.TempPath, $action)) {
        Rename-Item -LiteralPath $m.TempPath -NewName $m.FinalName
        Write-Host "Renamed temp -> $($m.FinalName)"
    } else {
        Write-Host "Skipped (ShouldProcess returned false): $action"
    }
}

Write-Host "Done. Renamed $($tempMap.Count) files."
