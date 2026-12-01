#Requires -Version 5.1
<#
.SYNOPSIS
  Replaces Frameworks\bypass.dylib inside the RYUMA EXTERNAL .ipa.

.DESCRIPTION
  Copies the source .ipa, swaps the nested dylib entry in place (everything
  else stays byte-identical), and writes a new .ipa next to it.

.PARAMETER Ipa
  Source .ipa path.

.PARAMETER Dylib
  Built bypass.dylib from the CI artifact.

.PARAMETER Out
  Output .ipa path. Defaults to <name>-gatespoof.ipa.

.PARAMETER Backup
  Directory for the original dylib. Defaults to .\backup.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Ipa,
    [Parameter(Mandatory = $true)][string]$Dylib,
    [string]$Out,
    [string]$Backup
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$Ipa = (Resolve-Path -LiteralPath $Ipa).Path
$Dylib = (Resolve-Path -LiteralPath $Dylib).Path
if (-not $Out) {
    $Out = [System.IO.Path]::Combine(
        [System.IO.Path]::GetDirectoryName($Ipa),
        ([System.IO.Path]::GetFileNameWithoutExtension($Ipa) + '-gatespoof.ipa'))
}
if (-not $Backup) {
    $Backup = [System.IO.Path]::Combine(
        [System.IO.Path]::GetDirectoryName($Ipa), 'backup')
}
if (-not (Test-Path -LiteralPath $Backup)) {
    New-Item -ItemType Directory -Path $Backup | Out-Null
}

$EntryName = 'Payload/ASSTAlKing.app/Frameworks/bypass.dylib'

Copy-Item -LiteralPath $Ipa -Destination $Out -Force

$zip = [System.IO.Compression.ZipFile]::Open($Out, 'Update')
try {
    $original = $zip.GetEntry($EntryName)
    if ($null -eq $original) {
        throw "Entry not found: $EntryName"
    }

    $backupPath = Join-Path $Backup 'bypass.dylib'
    $src = $original.Open()
    $dst = [System.IO.File]::Create($backupPath)
    try { $src.CopyTo($dst) } finally { $dst.Dispose(); $src.Dispose() }
    Write-Host "backed up original -> $backupPath"

    $original.Delete()

    $replacement = $zip.CreateEntry($EntryName, [System.IO.Compression.CompressionLevel]::Optimal)
    $bytes = [System.IO.File]::ReadAllBytes($Dylib)
    $stream = $replacement.Open()
    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }

    Write-Host ("injected {0} bytes -> {1}" -f $bytes.Length, $EntryName)
}
finally {
    $zip.Dispose()
}

Write-Host "wrote $Out"
Write-Host "next: sign it in eSign / your enterprise installer, then install."
