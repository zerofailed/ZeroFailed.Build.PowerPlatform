# <copyright file="_assertValidSolutions.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _assertValidSolutions {
    <#
    .SYNOPSIS
        Throws when a solution in 'PowerPlatformSolutions' isn't configured correctly.
    .DESCRIPTION
        Checks that each solution has a 'Name' and a 'SourcePath'. Each name must be a plain folder name that means the same folder on every operating system, and no two solutions can have the same name. Each name also names the solution's staging folder and packages folder, and the build deletes and replaces those folders. A name such as '..' or 'a/b' would point outside them, and two solutions with the same name would overwrite each other's files. The function ignores case when it compares names, because some file systems ignore case.
    .PARAMETER Solutions
        The solutions, as hashtables or objects with 'Name' and 'SourcePath' properties.
    .EXAMPLE
        _assertValidSolutions -Solutions $PowerPlatformSolutions

        Throws when one of the configured solutions isn't configured correctly.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]] $Solutions
    )

    foreach ($solution in $Solutions) {
        if (!$solution.Name -or !$solution.SourcePath) {
            throw "Each solution in 'PowerPlatformSolutions' must have a 'Name' and a 'SourcePath'."
        }
        $name = [string]$solution.Name
        if ($name -in '.', '..' -or $name.Trim() -ne $name -or $name.EndsWith('.') -or $name.IndexOfAny([char[]]'/\') -ge 0 -or $name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
            throw "The solution name '$name' isn't a valid folder name. A name can't be '.' or '..', start or end with a space, or end with '.'. It also can't contain '/', '\' or other characters that file names can't contain."
        }
    }

    $duplicateNames = @($Solutions | Group-Object { $_.Name } | Where-Object Count -gt 1 | ForEach-Object Name)
    if ($duplicateNames) {
        throw "Each solution in 'PowerPlatformSolutions' must have a different 'Name'. These names appear more than once: $($duplicateNames -join ', ')."
    }
}
