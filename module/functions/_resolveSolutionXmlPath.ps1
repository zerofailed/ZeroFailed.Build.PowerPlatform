# <copyright file="_resolveSolutionXmlPath.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _resolveSolutionXmlPath {
    <#
    .SYNOPSIS
        Finds the 'Solution.xml' file of an unpacked Dataverse solution.
    .DESCRIPTION
        Accepts the path of a 'Solution.xml' file, or of a folder that holds an unpacked solution. For a folder,
        the function looks for 'Other/Solution.xml', which 'pac solution unpack' creates. Then it looks for
        'src/Other/Solution.xml', which 'pac solution init' and 'pac solution clone' create.
    .PARAMETER Path
        The path of a 'Solution.xml' file, or of a folder that holds an unpacked solution.
    .EXAMPLE
        _resolveSolutionXmlPath -Path ./solutions/MySolution

        Returns the full path of './solutions/MySolution/src/Other/Solution.xml', when that file exists.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param (
        [Parameter(Mandatory)]
        [string] $Path
    )

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        return (Resolve-Path -LiteralPath $Path).Path
    }

    foreach ($relativePath in @('Other/Solution.xml', 'src/Other/Solution.xml')) {
        $candidate = Join-Path $Path $relativePath
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    throw "The path '$Path' isn't a 'Solution.xml' file, and the folder has no 'Other/Solution.xml' or 'src/Other/Solution.xml'."
}
