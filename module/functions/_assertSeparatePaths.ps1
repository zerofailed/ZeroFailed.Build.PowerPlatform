# <copyright file="_assertSeparatePaths.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _assertSeparatePaths {
    <#
    .SYNOPSIS
        Throws when one path is the same as another, or contains it.
    .DESCRIPTION
        The build deletes and replaces some folders, such as a solution's staged copy. This function stops it from deleting a folder that holds, or is inside, a folder it must keep, such as the solution's source. It compares full paths. On Windows and macOS, whose default file systems ignore case, it ignores case.
    .PARAMETER Path
        The folder that the build will delete or replace.
    .PARAMETER ProtectedPath
        The folder that the build must keep.
    .PARAMETER Message
        The start of the error message, which says what the two folders are.
    .PARAMETER AllowInsideProtectedPath
        Allows 'Path' to be inside 'ProtectedPath'. Use it to stop the build from deleting a folder that holds the repository, while still allowing folders inside the repository.
    .EXAMPLE
        _assertSeparatePaths -Path ./_staging/MySolution -ProtectedPath ./solutions/MySolution -Message "The staged copy of 'MySolution' can't overlap its source."

        Throws when the staged copy and the source are the same folder, or one of them is inside the other.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [string] $ProtectedPath,

        [Parameter(Mandatory)]
        [string] $Message,

        [Parameter()]
        [switch] $AllowInsideProtectedPath
    )

    $comparison = ($IsWindows -or $IsMacOS) ? [StringComparison]::OrdinalIgnoreCase : [StringComparison]::Ordinal
    $separator = [IO.Path]::DirectorySeparatorChar
    $fullPath = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($Path))
    $fullProtectedPath = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($ProtectedPath))

    # A root folder, such as '/', already ends with a separator
    $prefix = $fullPath.EndsWith($separator) ? $fullPath : $fullPath + $separator
    $protectedPrefix = $fullProtectedPath.EndsWith($separator) ? $fullProtectedPath : $fullProtectedPath + $separator

    if ($fullPath.Equals($fullProtectedPath, $comparison) -or
        (!$AllowInsideProtectedPath -and $fullPath.StartsWith($protectedPrefix, $comparison)) -or
        $fullProtectedPath.StartsWith($prefix, $comparison)) {
        throw "$Message The folders are '$fullPath' and '$fullProtectedPath'."
    }
}
