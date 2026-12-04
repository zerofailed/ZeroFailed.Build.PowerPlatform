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

    # Compare versions with four parts each, because .NET counts 2.16.1 as older than 2.16.1.0
    $toFourParts = { param ([version] $Version) [version]::new($Version.Major, $Version.Minor, [math]::Max($Version.Build, 0), [math]::Max($Version.Revision, 0)) }

    $installedVersion = _getPacCliVersion
    $pinnedVersion = $null
    if ($PacCliVersion -and [version]::TryParse($PacCliVersion, [ref]$pinnedVersion) -and (& $toFourParts $installedVersion) -ne (& $toFourParts $pinnedVersion)) {
        Write-Warning "The Power Platform CLI is version $installedVersion, but 'PacCliVersion' is $PacCliVersion. The build installs 'PacCliVersion' only when 'pac' is missing, so it uses the installed version."
    }
    if ((& $toFourParts $installedVersion) -lt (& $toFourParts ([version]$PacCliMinimumVersion))) {
        throw "The Power Platform CLI is version $installedVersion, but the build needs $PacCliMinimumVersion or later. To update it, run 'dotnet tool update --global Microsoft.PowerApps.CLI.Tool'."
    }

    Write-Build Green "Using the Power Platform CLI, version $installedVersion"
}
