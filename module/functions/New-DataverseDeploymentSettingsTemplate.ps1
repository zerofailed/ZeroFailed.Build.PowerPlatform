# <copyright file="New-DataverseDeploymentSettingsTemplate.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function New-DataverseDeploymentSettingsTemplate {
    <#
    .SYNOPSIS
        Creates a deployment settings template for a Dataverse solution zip file.
    .DESCRIPTION
        Runs 'pac solution create-settings' to create a deployment settings file from a solution zip file. The file lists the solution's environment variables and connection references, with empty values. Each target environment needs its own copy, with the values for that environment. The deployment then passes that copy to the solution import.

        The function creates the output folder if it doesn't exist, and replaces an existing file. It doesn't need a connection to a Dataverse environment.
    .PARAMETER SolutionZipPath
        The path of the solution zip file.
    .PARAMETER OutputPath
        The path of the deployment settings file to create.
    .EXAMPLE
        ```powershell
        New-DataverseDeploymentSettingsTemplate -SolutionZipPath ./_packages/powerplatform/Products/Products_1.2.3.45_Unmanaged.zip -OutputPath ./_packages/powerplatform/Products/deploymentSettings.template.json
        ```

        Creates the deployment settings template for the 'Products' solution, next to its zip file.
    .LINK
        Invoke-DataverseSolutionPack
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param (
        [Parameter(Mandatory)]
        [string] $SolutionZipPath,

        [Parameter(Mandatory)]
        [string] $OutputPath
    )

    if (!(Test-Path -LiteralPath $SolutionZipPath -PathType Leaf)) {
        throw "The solution zip file '$SolutionZipPath' doesn't exist."
    }
    if (Test-Path -LiteralPath $OutputPath -PathType Container) {
        throw "The output path '$OutputPath' is a folder. It must be the path of the file to create."
    }

    $outputFolder = Split-Path $OutputPath -Parent
    if ($outputFolder -and !(Test-Path -LiteralPath $outputFolder)) {
        New-Item -ItemType Directory -Path $outputFolder -Force | Out-Null
    }
    if (Test-Path -LiteralPath $OutputPath) {
        Remove-Item -LiteralPath $OutputPath -Force
    }

    _invokePac solution, create-settings, --solution-zip, $SolutionZipPath, --settings-file, $OutputPath

    if (!(Test-Path -LiteralPath $OutputPath -PathType Leaf)) {
        throw "'pac solution create-settings' reported success, but didn't create '$OutputPath'."
    }

    return Get-Item -LiteralPath $OutputPath
}
