# <copyright file="Set-DataverseSolutionVersion.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Set-DataverseSolutionVersion {
    <#
    .SYNOPSIS
        Sets the version of an unpacked Dataverse solution.
    .DESCRIPTION
        Writes the version to the 'SolutionManifest/Version' element of the solution's 'Solution.xml' file. The function changes only the text of that element, so the rest of the file, including its byte order mark, stays exactly as it was. The file must be UTF-8, which is the encoding that 'pac' writes.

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

    # Keep the file's byte order mark, if it has one. Only UTF-8 is supported, because the function writes the file back as UTF-8.
    $bytes = [IO.File]::ReadAllBytes($solutionXmlPath)
    $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $hasUtf16Bom = $bytes.Length -ge 2 -and (($bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) -or ($bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF))
    if ($hasUtf16Bom) {
        throw "The file '$solutionXmlPath' isn't UTF-8. The function can only change UTF-8 files, which is the encoding that 'pac' writes."
    }

    $xml = [xml]::new()
    $xml.Load($solutionXmlPath)

    $versionNode = $xml.SelectSingleNode('/ImportExportXml/SolutionManifest/Version')
    if (!$versionNode) {
        throw "The file '$solutionXmlPath' has no 'SolutionManifest/Version' element."
    }

    # Replace only the text of the Version element, so that every other byte of the file stays as it was
    $currentVersion = $versionNode.InnerText.Trim()
    $text = [IO.File]::ReadAllText($solutionXmlPath, [Text.UTF8Encoding]::new($false))
    $match = [regex]::Match($text, '(?s)<SolutionManifest\b.*?<Version>([^<]*)</Version>')
    if (!$match.Success -or $match.Groups[1].Value.Trim() -ne $currentVersion) {
        throw "Couldn't find the text of the 'SolutionManifest/Version' element in '$solutionXmlPath'. The element must be written as '<Version>$currentVersion</Version>'."
    }

    $versionText = $match.Groups[1]
    $newText = $text.Substring(0, $versionText.Index) + $normalisedVersion + $text.Substring($versionText.Index + $versionText.Length)

    # Check that the edit changed the element itself, and not, for example, a comment that holds the same text
    $newXml = [xml]::new()
    $newXml.LoadXml($newText)
    if ($newXml.SelectSingleNode('/ImportExportXml/SolutionManifest/Version').InnerText.Trim() -ne $normalisedVersion) {
        throw "Couldn't find the text of the 'SolutionManifest/Version' element in '$solutionXmlPath'. Text before the element, such as a comment, looks like the element."
    }

    if ($PSCmdlet.ShouldProcess($solutionXmlPath, "Set the solution version from '$currentVersion' to '$normalisedVersion'")) {
        [IO.File]::WriteAllText($solutionXmlPath, $newText, [Text.UTF8Encoding]::new($hasBom))
    }
}
