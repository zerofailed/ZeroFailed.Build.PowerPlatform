# <copyright file="_resolveSolutionExportTarget.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _resolveSolutionExportTarget {
    <#
    .SYNOPSIS
        Checks a solution's unique name and source folder before an export, and returns the folder to unpack into.
    .DESCRIPTION
        The folder to unpack into is 'SourcePath', or its 'src' folder for a project from 'pac solution init'. The function treats 'SourcePath' as a project when it has no 'Other/Solution.xml', and holds a '.cdsproj' file or a 'src/Other/Solution.xml' file. The packing tasks choose the folder the same way.

        The function throws when the unique name isn't valid, because it holds characters other than letters, digits and underscores, or when the folder isn't empty and doesn't hold an unpacked solution. It also throws when the folder holds a different solution, so that an export can't replace one solution's source with another.

        It makes no changes, so that a caller can check every solution before it changes any of them.
    .PARAMETER SolutionName
        The unique name of the solution in Dataverse.
    .PARAMETER SourcePath
        The folder that holds the solution's source, or the project from 'pac solution init'.
    .EXAMPLE
        _resolveSolutionExportTarget -SolutionName contoso_Products -SourcePath ./solutions/Products

        Returns the full path of './solutions/Products/src' when that folder is a project, and './solutions/Products' otherwise.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param (
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string] $SolutionName,

        [Parameter(Mandatory)]
        [string] $SourcePath
    )

    # Dataverse unique names hold only letters, digits and underscores. The name also becomes a file name.
    if ($SolutionName -notmatch '^[A-Za-z0-9_]+$') {
        throw "The solution name '$SolutionName' isn't a valid unique name. A unique name holds only letters, digits and underscores."
    }

    # Resolve a relative path against the PowerShell location, as 'Test-Path' does
    $SourcePath = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($SourcePath)
    if (Test-Path -LiteralPath $SourcePath -PathType Leaf) {
        throw "The source path '$SourcePath' is a file. It must be a folder."
    }

    # Prefer a solution unpacked at the top, as '_resolveSolutionXmlPath' does when the build packs it
    $isProject = !(Test-Path -LiteralPath (Join-Path $SourcePath 'Other/Solution.xml') -PathType Leaf) -and (
                 (Test-Path -LiteralPath (Join-Path $SourcePath 'src/Other/Solution.xml') -PathType Leaf) -or
                 [bool](Get-ChildItem -LiteralPath $SourcePath -Filter '*.cdsproj' -File -ErrorAction Ignore | Select-Object -First 1))
    $targetFolder = $isProject ? (Join-Path $SourcePath 'src') : $SourcePath

    $hasContent = (Test-Path -LiteralPath $targetFolder) -and [bool](Get-ChildItem -LiteralPath $targetFolder -Force | Select-Object -First 1)
    if ($hasContent) {
        $solutionXmlPath = Join-Path $targetFolder 'Other/Solution.xml'
        if (!(Test-Path -LiteralPath $solutionXmlPath -PathType Leaf)) {
            throw "The folder '$targetFolder' isn't empty, and has no 'Other/Solution.xml', so it doesn't hold an unpacked solution. Export into an empty folder, or into the solution's source."
        }
        # Dataverse ignores case in unique names
        $currentName = ([xml](Get-Content -LiteralPath $solutionXmlPath -Raw)).ImportExportXml.SolutionManifest.UniqueName
        if ($currentName -ne $SolutionName) {
            throw "The folder '$targetFolder' holds the solution '$currentName', not '$SolutionName'. Check the solution's unique name, or export into another folder."
        }
    }

    return $targetFolder
}
