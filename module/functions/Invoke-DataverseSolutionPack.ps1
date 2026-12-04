# <copyright file="Invoke-DataverseSolutionPack.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Invoke-DataverseSolutionPack {
    <#
    .SYNOPSIS
        Packs an unpacked Dataverse solution into a solution zip file.
    .DESCRIPTION
        Runs 'pac solution pack' to pack the solution in the source folder into a zip file. The zip file holds an unmanaged or a managed solution. The function creates the output folder if it doesn't exist, and replaces an existing zip file.

        Before it runs 'pac', the function checks that the source can produce the requested package type. The 'Managed' element in 'Solution.xml' records the package types that the source holds: 0 for unmanaged only, 1 for managed only, and 2 for both. A managed package needs the value 1 or 2. An unmanaged package needs the value 0 or 2.
    .PARAMETER SourcePath
        The path of an 'Other/Solution.xml' file, or of a folder that holds an unpacked solution. For a folder, the function looks for 'Other/Solution.xml', then for 'src/Other/Solution.xml'.
    .PARAMETER OutputPath
        The path of the zip file to create.
    .PARAMETER PackageType
        The package type: 'Unmanaged' (the default) or 'Managed'.
    .EXAMPLE
        ```powershell
        Invoke-DataverseSolutionPack -SourcePath ./solutions/Products -OutputPath ./_packages/Products_1.2.3.45_Unmanaged.zip
        ```

        Packs the solution in './solutions/Products' as an unmanaged solution.
    .EXAMPLE
        ```powershell
        Invoke-DataverseSolutionPack -SourcePath ./solutions/Products -OutputPath ./_packages/Products_1.2.3.45_Managed.zip -PackageType Managed
        ```

        Packs the same solution as a managed solution. The source must come from 'pac solution unpack --packagetype Both', or from 'pac solution init'.
    .LINK
        Get-DataverseSolutionVersion
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param (
        [Parameter(Mandatory)]
        [string] $SourcePath,

        [Parameter(Mandatory)]
        [string] $OutputPath,

        [Parameter()]
        [ValidateSet('Unmanaged', 'Managed')]
        [string] $PackageType = 'Unmanaged'
    )

    $packFolder = _getSolutionPackFolder -SourcePath $SourcePath -PackageType $PackageType

    $outputFolder = Split-Path $OutputPath -Parent
    if ($outputFolder -and !(Test-Path -LiteralPath $outputFolder)) {
        New-Item -ItemType Directory -Path $outputFolder -Force | Out-Null
    }
    if (Test-Path -LiteralPath $OutputPath) {
        Remove-Item -LiteralPath $OutputPath -Force
    }

    _invokePac solution, pack, --zipfile, $OutputPath, --folder, $packFolder, --packagetype, $PackageType

    if (!(Test-Path -LiteralPath $OutputPath)) {
        throw "'pac solution pack' reported success, but didn't create '$OutputPath'."
    }

    return Get-Item -LiteralPath $OutputPath
}
