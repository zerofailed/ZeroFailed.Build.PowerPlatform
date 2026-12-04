# <copyright file="_assertUniqueSolutionNames.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _assertUniqueSolutionNames {
    <#
    .SYNOPSIS
        Throws when two solutions in 'PowerPlatformSolutions' have the same name.
    .DESCRIPTION
        Each solution's name also names its staging folder and its packages folder, so two solutions with the same name would overwrite each other's files. Names are compared without regard to case, because some file systems ignore case.
    .PARAMETER Solutions
        The solutions, as hashtables with a 'Name' key.
    .EXAMPLE
        _assertUniqueSolutionNames -Solutions $PowerPlatformSolutions

        Throws when two of the configured solutions have the same name.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [hashtable[]] $Solutions
    )

    $duplicateNames = @($Solutions | Where-Object { $_.Name } | Group-Object { $_.Name } | Where-Object Count -gt 1 | ForEach-Object Name)
    if ($duplicateNames) {
        throw "Each solution in 'PowerPlatformSolutions' must have a different 'Name'. These names appear more than once: $($duplicateNames -join ', ')."
    }
}
