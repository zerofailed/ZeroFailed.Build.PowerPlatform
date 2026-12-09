# <copyright file="_replaceFolder.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _replaceFolder {
    <#
    .SYNOPSIS
        Replaces a folder with a copy of another folder's contents, and keeps the original if the copy fails.
    .DESCRIPTION
        Copies the new contents into a folder next to 'Path', named '.<name>.zf-new-<id>', so that the copy is on the same drive. Then it renames 'Path' to '.<name>.zf-old-<id>', renames the copy to 'Path', and deletes the original.

        Before it starts, the function deletes the '.zf-new-' folders that an interrupted run left behind, because they hold only partial copies. It doesn't delete '.zf-old-' folders, because one of them can hold the only copy of the original. It writes a warning that names each one.

        If the copy or a rename fails, the function puts the original folder back, and throws. If it can't delete the original after the replace, it writes a warning that names the folder.
    .PARAMETER Path
        The folder to replace. It doesn't have to exist.
    .PARAMETER NewContentPath
        The folder whose contents replace it.
    .EXAMPLE
        _replaceFolder -Path ./solutions/Products -NewContentPath /tmp/unpacked

        Makes './solutions/Products' hold exactly the files in '/tmp/unpacked'.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [string] $NewContentPath
    )

    # Resolve a relative path against the PowerShell location, as 'Test-Path' does
    $fullPath = [IO.Path]::TrimEndingDirectorySeparator($PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path))
    $parent = Split-Path $fullPath -Parent
    $leaf = Split-Path $fullPath -Leaf
    $id = [guid]::NewGuid()
    $newPath = Join-Path $parent ".$leaf.zf-new-$id"
    $oldPath = Join-Path $parent ".$leaf.zf-old-$id"

    if (Test-Path -LiteralPath $parent) {
        foreach ($leftover in (Get-ChildItem -LiteralPath $parent -Directory -Force -Filter ".$leaf.zf-*")) {
            if ($leftover.Name -like "*.zf-new-*") {
                Remove-Item -LiteralPath $leftover.FullName -Recurse -Force -ErrorAction Stop
            }
            else {
                Write-Warning "'$($leftover.FullName)' is left from an interrupted run, and can hold the original of '$fullPath'. Check it, then delete it."
            }
        }
    }

    New-Item -ItemType Directory -Path $newPath -Force -ErrorAction Stop | Out-Null
    try {
        Get-ChildItem -LiteralPath $NewContentPath -Force | Copy-Item -Destination $newPath -Recurse -Force -ErrorAction Stop
    }
    catch {
        Remove-Item -LiteralPath $newPath -Recurse -Force -ErrorAction Ignore
        throw
    }

    $hadOriginal = Test-Path -LiteralPath $fullPath
    try {
        if ($hadOriginal) { Move-Item -LiteralPath $fullPath -Destination $oldPath -ErrorAction Stop }
        Move-Item -LiteralPath $newPath -Destination $fullPath -ErrorAction Stop
    }
    catch {
        if ($hadOriginal -and (Test-Path -LiteralPath $oldPath) -and !(Test-Path -LiteralPath $fullPath)) {
            Move-Item -LiteralPath $oldPath -Destination $fullPath -ErrorAction Stop
        }
        Remove-Item -LiteralPath $newPath -Recurse -Force -ErrorAction Ignore
        throw
    }

    if ($hadOriginal) {
        try {
            Remove-Item -LiteralPath $oldPath -Recurse -Force -ErrorAction Stop
        }
        catch {
            Write-Warning "Replaced '$fullPath', but couldn't delete the original, in '$oldPath'. Delete it yourself. $($_.Exception.Message)"
        }
    }
}
