# <copyright file="pac.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/pac.properties.ps1

# Synopsis: Checks that the Power Platform CLI ('pac') is installed and at the minimum version, installing it as a .NET global tool when it's missing.
task ensurePacCli -If { !$SkipEnsurePacCli } -After InitCore {

    if (!(Get-Command pac -ErrorAction Ignore)) {
        Write-Build White "The Power Platform CLI isn't on the PATH. Checking for the .NET global tool, and installing it if it's missing ($($PacCliVersion ? "version $PacCliVersion" : 'latest version'))."
        $installArgs = @{ Name = 'Microsoft.PowerApps.CLI.Tool'; Global = $true }
        if ($PacCliVersion) { $installArgs.Version = $PacCliVersion }
        Install-DotNetTool @installArgs
    }

    $installedVersion = _getPacCliVersion
    if ($installedVersion -lt [version]$PacCliMinimumVersion) {
        throw "The Power Platform CLI is version $installedVersion, but the build needs $PacCliMinimumVersion or later. To update it, run 'dotnet tool update --global Microsoft.PowerApps.CLI.Tool'."
    }

    Write-Build Green "Using the Power Platform CLI, version $installedVersion"
}
