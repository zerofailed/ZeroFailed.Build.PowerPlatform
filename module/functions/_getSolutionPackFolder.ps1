# <copyright file="_getSolutionPackFolder.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function _getSolutionPackFolder {
    <#
    .SYNOPSIS
        Returns the folder that 'pac solution pack' reads for an unpacked solution, after checking that the source can produce a package type.
    .DESCRIPTION
        'pac solution pack' reads the folder that holds 'Other/Solution.xml'. The function finds 'Solution.xml', checks that it's in a folder named 'Other', and returns the parent of that folder.

        It also checks that the source can produce the package type. The 'Managed' element in 'Solution.xml' records the package types that the source holds: 0 for unmanaged only, 1 for managed only, and 2 for both. A managed package needs the value 1 or 2. An unmanaged package needs the value 0 or 2.
    .PARAMETER SourcePath
        The path of an 'Other/Solution.xml' file, or of a folder that holds an unpacked solution.
    .PARAMETER PackageType
        The package type: 'Unmanaged' or 'Managed'.
    .EXAMPLE
        _getSolutionPackFolder -SourcePath ./solutions/MySolution -PackageType Unmanaged

        Returns the full path of './solutions/MySolution/src' for a project from 'pac solution init'.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param (
        [Parameter(Mandatory)]
        [string] $SourcePath,

        [Parameter(Mandatory)]
        [ValidateSet('Unmanaged', 'Managed')]
        [string] $PackageType
    )

    $solutionXmlPath = _resolveSolutionXmlPath -Path $SourcePath

    $otherFolder = Split-Path $solutionXmlPath -Parent
    if ((Split-Path $otherFolder -Leaf) -ne 'Other') {
        throw "The file '$solutionXmlPath' must be in a folder named 'Other', because 'pac solution pack' reads the folder that holds 'Other'."
    }
    $packFolder = Split-Path $otherFolder -Parent

    $xml = [xml]::new()
    $xml.Load($solutionXmlPath)
    $managedNode = $xml.SelectSingleNode('/ImportExportXml/SolutionManifest/Managed')
    $managedValue = $managedNode ? $managedNode.InnerText.Trim() : ''
    $sourcePackageType = switch ($managedValue) {
        '0' { 'Unmanaged' }
        '1' { 'Managed' }
        '2' { 'Both' }
        default { throw "The file '$solutionXmlPath' has no 'SolutionManifest/Managed' element with the value 0, 1 or 2." }
    }
    if ($sourcePackageType -ne 'Both' -and $sourcePackageType -ne $PackageType) {
        throw "Can't pack the solution in '$packFolder' as $PackageType, because its source was unpacked as $sourcePackageType only. To pack both package types, unpack the solution with '--packagetype Both'."
    }

    return $packFolder
}
