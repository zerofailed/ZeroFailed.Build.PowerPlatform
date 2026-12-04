# <copyright file="Set-DataverseSolutionVersion.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Set-DataverseSolutionVersion {
    <#
    .SYNOPSIS
        Sets the version of an unpacked Dataverse solution.
    .DESCRIPTION
        Writes the version to the 'SolutionManifest/Version' element of the solution's 'Solution.xml' file. The function changes nothing else in the file. It keeps the file's whitespace, comments, line endings and byte order mark.

        The version must have four parts: major.minor.build.revision. Dataverse reads a solution version as a System.Version from .NET, so each part must be a whole number from 0 to 2147483647. The function checks the version before it changes the file.
    .PARAMETER Path
        The path of a 'Solution.xml' file, or of a folder that holds an unpacked solution. For a folder, the function looks for 'Other/Solution.xml', then for 'src/Other/Solution.xml'.
    .PARAMETER Version
        The version to set, for example '1.2.3.45'.
    .EXAMPLE
        ```powershell
        Set-DataverseSolutionVersion -Path ./solutions/MySolution -Version 1.2.3.45
        ```

        Sets the version of the solution in './solutions/MySolution' to 1.2.3.45.
    .EXAMPLE
        ```powershell
        Set-DataverseSolutionVersion -Path ./solutions/MySolution -Version 1.2.3.45 -WhatIf
        ```

        Reports the change, without changing the file.
    .LINK
        Get-DataverseSolutionVersion
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param (
        [Parameter(Mandatory, Position = 0)]
        [string] $Path,

        [Parameter(Mandatory, Position = 1)]
        [string] $Version
    )

    $parts = $Version.Trim() -split '\.'
    if ($parts.Count -ne 4) {
        throw "The solution version '$Version' must have four parts: major.minor.build.revision."
    }
    foreach ($part in $parts) {
        $value = 0
        if ($part -notmatch '^\d+$' -or ![int]::TryParse($part, [ref]$value)) {
            throw "Each part of the solution version '$Version' must be a whole number from 0 to $([int]::MaxValue). The part '$part' isn't."
        }
    }
    $normalisedVersion = ([version]$Version.Trim()).ToString()

    $solutionXmlPath = _resolveSolutionXmlPath -Path $Path

    # Keep the file's byte order mark, if it has one
    $bytes = [IO.File]::ReadAllBytes($solutionXmlPath)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF

    $xml = [xml]::new()
    $xml.PreserveWhitespace = $true
    $xml.Load($solutionXmlPath)

    $versionNode = $xml.SelectSingleNode('/ImportExportXml/SolutionManifest/Version')
    if (!$versionNode) {
        throw "The file '$solutionXmlPath' has no 'SolutionManifest/Version' element."
    }

    $currentVersion = $versionNode.InnerText.Trim()
    if ($PSCmdlet.ShouldProcess($solutionXmlPath, "Set the solution version from '$currentVersion' to '$normalisedVersion'")) {
        $versionNode.InnerText = $normalisedVersion

        $settings = [Xml.XmlWriterSettings]::new()
        $settings.Encoding = [Text.UTF8Encoding]::new($hasBom)
        $settings.NewLineHandling = [Xml.NewLineHandling]::None
        $writer = [Xml.XmlWriter]::Create($solutionXmlPath, $settings)
        try {
            $xml.Save($writer)
        }
        finally {
            $writer.Dispose()
        }
    }
}
