# <copyright file="checker.tasks.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

. $PSScriptRoot/checker.properties.ps1

# Synopsis: Runs the Solution Checker on each packed solution, and fails the build when the results exceed the thresholds. Writes the results to '<PackagesDir>/solutionchecker/<Name>'. Off by default.
task runSolutionChecker -If {
    if ($SkipSolutionChecker -or $SkipSolutionPacking -or $PowerPlatformSolutions.Count -eq 0) { return $false }
    if (!$script:PowerPlatformSolutionPackages) {
        Write-Warning "No solutions were packed in this build, so the Solution Checker has nothing to check. The 'packSolutions' task runs in the 'Build' stage."
        return $false
    }
    $true
} -After AnalysisCore {

    # Check the settings before 'connectPowerPlatform' signs in, so that a configuration mistake doesn't cost a sign-in
    $failOnSeverity = @('Critical', 'High', 'Medium', 'Low', 'Informational', 'None') | Where-Object { $_ -eq "$SolutionCheckerFailOnSeverity".Trim() }
    if (!$failOnSeverity) {
        throw "'SolutionCheckerFailOnSeverity' is '$SolutionCheckerFailOnSeverity'. It must be Critical, High, Medium, Low, Informational or None."
    }
    $maxIssues = $null
    if ("$SolutionCheckerMaxIssues".Trim()) {
        $parsed = 0
        if (![int]::TryParse("$SolutionCheckerMaxIssues".Trim(), [ref] $parsed) -or $parsed -lt 0) {
            throw "'SolutionCheckerMaxIssues' is '$SolutionCheckerMaxIssues'. It must be empty, for no limit, or a whole number from 0."
        }
        $maxIssues = $parsed
    }
    $ruleOverridesPath = $null
    if ("$SolutionCheckerRuleOverridesPath".Trim()) {
        $path = "$SolutionCheckerRuleOverridesPath".Trim()
        $ruleOverridesPath = [IO.Path]::IsPathRooted($path) ? $path : (Join-Path $here $path)
        if (!(Test-Path -LiteralPath $ruleOverridesPath -PathType Leaf)) {
            throw "The rule overrides file '$ruleOverridesPath', from 'SolutionCheckerRuleOverridesPath', doesn't exist."
        }
    }
    $excludedFiles = @($SolutionCheckerExcludedFiles | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    $script:SolutionCheckerSettings = @{
        FailOnSeverity = $failOnSeverity
        MaxIssues = $maxIssues
        RuleOverridesPath = $ruleOverridesPath
        ExcludedFiles = $excludedFiles
    }
}, connectPowerPlatform, {

    $settings = $script:SolutionCheckerSettings
    $severities = @('Critical', 'High', 'Medium', 'Low', 'Informational')
    $reportedSeverities = $settings.FailOnSeverity -eq 'None' ? @() : $severities[0..$severities.IndexOf($settings.FailOnSeverity)]

    # Start from an empty folder, so that the results come only from this build
    $outputRoot = Join-Path $PackagesDir 'solutionchecker'
    if (Test-Path -LiteralPath $outputRoot) { Remove-Item -LiteralPath $outputRoot -Recurse -Force }

    $results = @{}
    $failures = [System.Collections.Generic.List[string]]::new()
    foreach ($solutionPackages in ($script:PowerPlatformSolutionPackages | Group-Object { $_.Name })) {
        # Every package type has the same components. Prefer the unmanaged zip.
        $package = $solutionPackages.Group | Sort-Object { $_.PackageType -ne 'Unmanaged' } | Select-Object -First 1
        $outputPath = Join-Path $outputRoot $package.Name
        Write-Build Green "Running the Solution Checker on the solution '$($package.Name)', from '$($package.Path)'"

        $checkerArguments = @{
            SolutionZipPath = $package.Path
            OutputPath = $outputPath
            EnvironmentUrl = "$SolutionCheckerEnvironmentUrl".Trim()
            RuleSet = "$SolutionCheckerRuleSet".Trim()
            Geo = "$SolutionCheckerGeo".Trim()
            RuleOverridesPath = $settings.RuleOverridesPath
            ExcludedFiles = $settings.ExcludedFiles
        }
        $sarifFiles = Invoke-DataverseSolutionChecker @checkerArguments

        $testArguments = @{ Path = $sarifFiles.FullName; FailOnSeverity = $settings.FailOnSeverity }
        if ($null -ne $settings.MaxIssues) { $testArguments.MaxIssues = $settings.MaxIssues }
        $result = Test-SolutionCheckerResult @testArguments
        $results[$package.Name] = $result

        $summary = ($result.Counts.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)" }) -join ', '
        # List the issues that fail the build. When there are too many issues, list them all.
        $tooManyIssues = $null -ne $settings.MaxIssues -and $result.IssueCount -gt $settings.MaxIssues
        $reportedIssues = $tooManyIssues ? $result.Issues : @($result.Issues | Where-Object Severity -in $reportedSeverities)
        foreach ($issue in $reportedIssues) {
            Write-Build Yellow "  $($issue.Severity): $($issue.RuleId) at $($issue.Location ?? 'an unknown location'). $($issue.Message)"
        }
        if ($result.Passed) {
            Write-Build Green "The solution '$($package.Name)' passed the Solution Checker, with these issues: $summary. The results are in '$outputPath'"
        }
        else {
            Write-Build Red "The solution '$($package.Name)' failed the Solution Checker, with these issues: $summary. The results are in '$outputPath'"
            $failures.Add("The solution '$($package.Name)': $($result.Failures -join ' ')")
        }
    }

    $script:PowerPlatformSolutionCheckerResults = $results
    if ($failures.Count -gt 0) {
        throw "The Solution Checker results exceed the thresholds in 'SolutionCheckerFailOnSeverity' or 'SolutionCheckerMaxIssues'.$([Environment]::NewLine)$($failures -join [Environment]::NewLine)$([Environment]::NewLine)The SARIF files are in '$outputRoot'."
    }
}
