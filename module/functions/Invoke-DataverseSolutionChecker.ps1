# <copyright file="Invoke-DataverseSolutionChecker.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Invoke-DataverseSolutionChecker {
    <#
    .SYNOPSIS
        Runs the Solution Checker on a Dataverse solution zip file, and returns the SARIF files that hold its results.
    .DESCRIPTION
        Runs 'pac solution check' to upload a solution zip file to the Power Apps Checker service. The service checks the solution against a rule set, and returns its results as zip files. The function extracts each zip file into a folder of the same name, and returns the SARIF files.

        'pac' must be signed in to the tenant. The function doesn't sign in.

        The output folder must be empty or not exist, so that the function returns only the results of this run. The function creates the folder if it doesn't exist.

        To decide whether the results pass, pass the SARIF files to Test-SolutionCheckerResult.
    .PARAMETER SolutionZipPath
        The path of the solution zip file to check. 'pac' reads the path as a pattern, so it can't contain the characters * ? [ ] { }.
    .PARAMETER OutputPath
        The folder for the results. It must be empty or not exist.
    .PARAMETER EnvironmentUrl
        The URL or ID of the Dataverse environment that 'pac' uses to reach the service. When empty, 'pac' uses the environment of the active authentication profile.
    .PARAMETER RuleSet
        The rule set to check against: 'Solution Checker', 'AppSource Certification', or the ID of a rule set. When empty, 'pac' uses 'Solution Checker'.
    .PARAMETER Geo
        The geography of the Power Apps Checker service to use, for example 'Europe' or 'UnitedKingdom'. When empty, 'pac' chooses it.
    .PARAMETER RuleOverridesPath
        The path of a JSON file that changes the severity of rules, for example [{"Id":"meta-remove-dup-reg","OverrideLevel":"Medium"}].
    .PARAMETER ExcludedFiles
        Files in the solution for the service to skip. Each value is a file name or a pattern, and can't contain a comma.
    .EXAMPLE
        ```powershell
        Invoke-DataverseSolutionChecker -SolutionZipPath ./_packages/powerplatform/Products/Products_1.2.3.45_Unmanaged.zip -OutputPath ./_packages/solutionchecker/Products
        ```

        Checks the 'Products' solution against the 'Solution Checker' rule set, and returns the SARIF files.
    .EXAMPLE
        ```powershell
        $sarifFiles = Invoke-DataverseSolutionChecker -SolutionZipPath ./Products.zip -OutputPath ./checker -Geo Europe -RuleOverridesPath ./ruleOverrides.json
        Test-SolutionCheckerResult -Path $sarifFiles.FullName -FailOnSeverity Medium
        ```

        Checks a solution in the European service, with changed rule severities, and fails on issues of Medium severity or higher.
    .LINK
        Test-SolutionCheckerResult
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param (
        [Parameter(Mandatory)]
        [string] $SolutionZipPath,

        [Parameter(Mandatory)]
        [string] $OutputPath,

        [Parameter()]
        [string] $EnvironmentUrl,

        [Parameter()]
        [string] $RuleSet,

        [Parameter()]
        [string] $Geo,

        [Parameter()]
        [string] $RuleOverridesPath,

        [Parameter()]
        [string[]] $ExcludedFiles
    )

    if (!(Test-Path -LiteralPath $SolutionZipPath -PathType Leaf)) {
        throw "The solution zip file '$SolutionZipPath' doesn't exist."
    }
    if ($RuleOverridesPath -and !(Test-Path -LiteralPath $RuleOverridesPath -PathType Leaf)) {
        throw "The rule overrides file '$RuleOverridesPath' doesn't exist."
    }
    $excluded = @($ExcludedFiles | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    $withComma = $excluded | Where-Object { $_.Contains(',') } | Select-Object -First 1
    if ($withComma) {
        throw "The excluded file '$withComma' contains a comma. 'pac' separates excluded files with commas, so give each one as a separate value."
    }
    if (Test-Path -LiteralPath $OutputPath -PathType Leaf) {
        throw "The output path '$OutputPath' is a file. It must be a folder."
    }
    if ((Test-Path -LiteralPath $OutputPath) -and (Get-ChildItem -LiteralPath $OutputPath -Force | Select-Object -First 1)) {
        throw "The output folder '$OutputPath' isn't empty. Use an empty folder, so that the results come only from this run."
    }

    # 'pac' reads the solution path as a pattern, so a path with pattern characters could match other files, or none
    $solutionZipFullPath = Convert-Path -LiteralPath $SolutionZipPath
    if ($solutionZipFullPath.IndexOfAny([char[]]'*?[]{}') -ge 0) {
        throw "The path of the solution zip file '$solutionZipFullPath' contains one of the characters * ? [ ] { }. 'pac solution check' reads the path as a pattern, so move or rename the file."
    }

    New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
    # 'pac' resolves relative paths against its own working folder, so pass full paths
    $outputFolder = Convert-Path -LiteralPath $OutputPath
    $arguments = @('solution', 'check', '--path', $solutionZipFullPath, '--outputDirectory', $outputFolder)
    if ($EnvironmentUrl) { $arguments += '--environment', $EnvironmentUrl }
    if ($RuleSet) { $arguments += '--ruleSet', $RuleSet }
    if ($Geo) { $arguments += '--geo', $Geo }
    if ($RuleOverridesPath) { $arguments += '--ruleLevelOverride', (Convert-Path -LiteralPath $RuleOverridesPath) }
    if ($excluded) { $arguments += '--excludedFiles', ($excluded -join ',') }

    _invokePac $arguments

    # The service returns zip files that hold the SARIF files. Compare extensions without case, which '-Filter' doesn't do on Linux.
    $zipFiles = @(Get-ChildItem -LiteralPath $outputFolder -File -Recurse | Where-Object { $_.Extension -eq '.zip' })
    foreach ($zipFile in $zipFiles) {
        Expand-Archive -LiteralPath $zipFile.FullName -DestinationPath (Join-Path $zipFile.DirectoryName $zipFile.BaseName) -Force
    }

    $sarifFiles = @(Get-ChildItem -LiteralPath $outputFolder -File -Recurse | Where-Object { $_.Extension -eq '.sarif' })
    if (!$sarifFiles) {
        throw "'pac solution check' reported success, but didn't write a SARIF file to '$outputFolder'."
    }

    return $sarifFiles
}
