# <copyright file="Get-DataverseSolutionVersion.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Get-DataverseSolutionVersion {
    <#
    .SYNOPSIS
        Gets the version of an unpacked Dataverse solution.
    .DESCRIPTION
        Reads the version from the 'SolutionManifest/Version' element of the solution's 'Solution.xml' file. A solution version has two to four parts, for example '1.0' or '1.2.3.4'.
    .PARAMETER Path
        The path of a 'Solution.xml' file, or of a folder that holds an unpacked solution. For a folder, the function looks for 'Other/Solution.xml', then for 'src/Other/Solution.xml'.
    .EXAMPLE
        ```powershell
        Get-DataverseSolutionVersion -Path ./solutions/MySolution
        ```

        Returns the solution's version as a [version], for example 1.0.
    .LINK
        Set-DataverseSolutionVersion
    #>
    [CmdletBinding()]
    [OutputType([version])]
    param (
        [Parameter(Mandatory, Position = 0)]
        [string] $Path
    )

    $solutionXmlPath = _resolveSolutionXmlPath -Path $Path
    $xml = [xml]::new()
    $xml.Load($solutionXmlPath)

    $versionNode = $xml.SelectSingleNode('/ImportExportXml/SolutionManifest/Version')
    if (!$versionNode) {
        throw "The file '$solutionXmlPath' has no 'SolutionManifest/Version' element."
    }

    $version = $null
    if (![version]::TryParse($versionNode.InnerText.Trim(), [ref]$version)) {
        throw "The version '$($versionNode.InnerText)' in '$solutionXmlPath' isn't a valid version number."
    }

    return $version
}
