# <copyright file="Export-DataverseSolutionSource.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Export-DataverseSolutionSource {
    <#
    .SYNOPSIS
        Exports a solution from a Dataverse environment, and unpacks it into a source folder.
    .DESCRIPTION
        Runs 'pac solution export' to export the solution as a zip file, then 'pac solution unpack' to unpack it. With the package type 'Both', the function exports the solution twice, as unmanaged and as managed, and unpacks both into one source. The build can then pack either package type from that source.

        The function unpacks into a temporary folder first. It changes the source folder only after the export and the unpack have both succeeded, so a failed export leaves the source as it was.

        With -Clean, the function replaces the source folder with the new files. Components that someone deleted in the environment then disappear from the source. The function writes a warning that names each top-level item it removes. It copies the new files to a folder next to the source folder first, so that a failed copy leaves the source as it was. Without -Clean, the function only adds and replaces files, and a failed copy can leave some files replaced. 'pac solution unpack' doesn't delete files itself on every operating system, so the function does the cleaning.

        The source folder is 'SourcePath', or its 'src' folder for a project from 'pac solution init'. The function treats 'SourcePath' as a project when it has no 'Other/Solution.xml', and holds a '.cdsproj' file or a 'src/Other/Solution.xml' file. The source folder must be empty or not exist, or hold an unpacked copy of the same solution. The function refuses to write to another folder, so that it can't mix the solution's files with others, delete them, or replace one solution with another.

        'pac' must be signed in to the tenant. The function doesn't sign in.
    .PARAMETER SolutionName
        The unique name of the solution in Dataverse, for example 'contoso_Products'. It holds only letters, digits and underscores.
    .PARAMETER SourcePath
        The folder that holds the solution's source, or the project from 'pac solution init'. The function creates it if it doesn't exist.
    .PARAMETER EnvironmentUrl
        The URL or ID of the Dataverse environment to export from. When empty, 'pac' uses the environment of the active authentication profile.
    .PARAMETER PackageType
        The package types to unpack: 'Unmanaged' (the default) or 'Both'. Use 'Both' when the build must pack a managed solution from the source.
    .PARAMETER Include
        The solution settings to include in the export, such as 'autonumbering' or 'calendar'. 'pac solution export' lists the values.
    .PARAMETER Clean
        Replace the source folder with the new files, so that files the export no longer has disappear.
    .EXAMPLE
        ```powershell
        Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath ./solutions/Products -EnvironmentUrl https://contoso-dev.crm.dynamics.com -Clean
        ```

        Exports the unmanaged solution from the development environment, and replaces the source in './solutions/Products' with it.
    .EXAMPLE
        ```powershell
        Export-DataverseSolutionSource -SolutionName contoso_Products -SourcePath ./solutions/Products -PackageType Both -Include autonumbering, calendar
        ```

        Exports the solution as unmanaged and as managed, with two of its settings, and unpacks both into the source. Keeps files that the export doesn't replace.
    .LINK
        Invoke-DataverseSolutionPack
    #>
    [CmdletBinding()]
    [OutputType([System.IO.DirectoryInfo])]
    param (
        [Parameter(Mandatory)]
        [string] $SolutionName,

        [Parameter(Mandatory)]
        [string] $SourcePath,

        [Parameter()]
        [string] $EnvironmentUrl,

        [Parameter()]
        [ValidateSet('Unmanaged', 'Both')]
        [string] $PackageType = 'Unmanaged',

        [Parameter()]
        [string[]] $Include,

        [Parameter()]
        [switch] $Clean
    )

    $includeValues = @($Include | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    $withComma = $includeValues | Where-Object { $_.Contains(',') } | Select-Object -First 1
    if ($withComma) {
        throw "The include value '$withComma' contains a comma. Give each setting as a separate value."
    }

    $targetFolder = _resolveSolutionExportTarget -SolutionName $SolutionName -SourcePath $SourcePath

    $workFolder = Join-Path ([IO.Path]::GetTempPath()) "zf-export-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $workFolder -ErrorAction Stop | Out-Null
    try {
        $unmanagedZip = Join-Path $workFolder "$SolutionName.zip"
        $managedZip = Join-Path $workFolder "$($SolutionName)_managed.zip"
        $exportArguments = @('--name', $SolutionName, '--async')
        if ($EnvironmentUrl) { $exportArguments += '--environment', $EnvironmentUrl }
        if ($includeValues) { $exportArguments += '--include', ($includeValues -join ',') }

        _invokePac (@('solution', 'export', '--path', $unmanagedZip) + $exportArguments)
        if ($PackageType -eq 'Both') {
            # 'pac solution unpack --packagetype Both' finds the managed zip next to the unmanaged one, by its name
            _invokePac (@('solution', 'export', '--path', $managedZip, '--managed') + $exportArguments)
        }

        $unpackedFolder = Join-Path $workFolder 'unpacked'
        _invokePac solution, unpack, --zipfile, $unmanagedZip, --folder, $unpackedFolder, --packagetype, $PackageType

        # Check what pac unpacked before changing the source
        $unpackedSolutionXml = Join-Path $unpackedFolder 'Other/Solution.xml'
        if (!(Test-Path -LiteralPath $unpackedSolutionXml -PathType Leaf)) {
            throw "'pac solution unpack' reported success, but didn't create 'Other/Solution.xml'."
        }
        $uniqueName = ([xml](Get-Content -LiteralPath $unpackedSolutionXml -Raw)).ImportExportXml.SolutionManifest.UniqueName
        if ($uniqueName -ne $SolutionName) {
            throw "The export has the unique name '$uniqueName', not '$SolutionName'."
        }

        if ($Clean) {
            # Name what the replace removes at the top level, such as a component type that the solution no longer has, or a file that someone added
            if (Test-Path -LiteralPath $targetFolder) {
                $newNames = @(Get-ChildItem -LiteralPath $unpackedFolder -Force).Name
                $removed = @(Get-ChildItem -LiteralPath $targetFolder -Force | Where-Object Name -notin $newNames).Name
                if ($removed) {
                    Write-Warning "The export of '$SolutionName' doesn't have these items, so they will be removed from '$targetFolder': $($removed -join ', ')."
                }
            }
            _replaceFolder -Path $targetFolder -NewContentPath $unpackedFolder
        }
        else {
            New-Item -ItemType Directory -Path $targetFolder -Force -ErrorAction Stop | Out-Null
            Get-ChildItem -LiteralPath $unpackedFolder -Force | Copy-Item -Destination $targetFolder -Recurse -Force -ErrorAction Stop
        }
    }
    finally {
        Remove-Item -LiteralPath $workFolder -Recurse -Force -ErrorAction Ignore
    }

    return Get-Item -LiteralPath $targetFolder
}
