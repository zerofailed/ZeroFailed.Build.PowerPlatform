# <copyright file="Test-SolutionCheckerResult.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

function Test-SolutionCheckerResult {
    <#
    .SYNOPSIS
        Reads the SARIF files from the Solution Checker, counts the issues by severity, and tests them against thresholds.
    .DESCRIPTION
        Reads each SARIF file that the Power Apps Checker service returns, and lists its issues. Each issue has one of five severities, from the highest: Critical, High, Medium, Low and Informational. The function reads the severity from the 'properties.severity' value of the result, or else from the result's rule. It skips results that aren't failures, because their 'kind' isn't 'fail', and results with a suppression that is in effect.

        The results fail when either threshold is exceeded:

        - FailOnSeverity: an issue has this severity or a higher one.
        - MaxIssues: there are more issues, of any severity, than this number.

        The function doesn't throw when the results fail. It returns an object whose 'Passed' property is false, and whose 'Failures' property says why. It throws when it can't read a file, or when an issue has no severity that it recognises.

        The object has these properties:

        - Passed: true when the results pass both thresholds.
        - Failures: why the results fail, or nothing when they pass.
        - IssueCount: the number of issues.
        - Counts: the number of issues of each severity, from Critical to Informational.
        - Issues: each issue, with its RuleId, Severity, Message, Location and File, from the highest severity.
    .PARAMETER Path
        The paths of SARIF files, or of folders. The function reads every '.sarif' file in a folder and its subfolders.
    .PARAMETER FailOnSeverity
        The lowest severity that fails the results: 'Critical', 'High' (the default), 'Medium', 'Low' or 'Informational'. 'None' never fails the results because of a severity.
    .PARAMETER MaxIssues
        The most issues, of any severity, that the results can have and still pass. When you leave it out, there is no limit.
    .EXAMPLE
        ```powershell
        $result = Test-SolutionCheckerResult -Path ./_packages/solutionchecker/Products
        if (!$result.Passed) { throw ($result.Failures -join ' ') }
        ```

        Fails when the results of the 'Products' solution have an issue of High or Critical severity.
    .EXAMPLE
        ```powershell
        Test-SolutionCheckerResult -Path ./checker -FailOnSeverity None -MaxIssues 20
        ```

        Ignores the severity, and fails when there are more than 20 issues.
    .LINK
        Invoke-DataverseSolutionChecker
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param (
        [Parameter(Mandatory)]
        [string[]] $Path,

        [Parameter()]
        [ValidateSet('Critical', 'High', 'Medium', 'Low', 'Informational', 'None')]
        [string] $FailOnSeverity = 'High',

        [Parameter()]
        [ValidateRange(0, [int]::MaxValue)]
        [Nullable[int]] $MaxIssues
    )

    $severities = @('Critical', 'High', 'Medium', 'Low', 'Informational')
    # 'ValidateSet' ignores case, but 'IndexOf' doesn't, so use the standard spelling
    $FailOnSeverity = $severities + 'None' | Where-Object { $_ -eq $FailOnSeverity }

    $files = foreach ($item in $Path) {
        if (!(Test-Path -LiteralPath $item)) {
            throw "The path '$item' doesn't exist."
        }
        if (Test-Path -LiteralPath $item -PathType Container) {
            Get-ChildItem -LiteralPath $item -File -Recurse | Where-Object { $_.Extension -eq '.sarif' }
        }
        else {
            Get-Item -LiteralPath $item
        }
    }
    # Linux file names can differ only in case
    $files = @($files | Sort-Object FullName -Unique -CaseSensitive)
    if (!$files) {
        throw "There are no SARIF files in '$($Path -join "', '")'."
    }

    $issues = foreach ($file in $files) {
        try {
            $sarif = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -Depth 100
        }
        catch {
            throw "Couldn't read the SARIF file '$($file.FullName)'. $($_.Exception.Message)"
        }
        if ($sarif -isnot [pscustomobject] -or $null -eq $sarif.runs) {
            throw "The file '$($file.FullName)' isn't a SARIF file: it has no 'runs'."
        }

        foreach ($run in $sarif.runs) {
            $rules = @($run.tool.driver.rules)
            foreach ($result in $run.results) {
                # A result is a failure unless its 'kind' says otherwise. A suppression is in effect unless its status is 'underReview' or 'rejected'.
                if ($result.kind -and $result.kind -ne 'fail') { continue }
                if ($result.suppressions | Where-Object { $_.status -notin 'underReview', 'rejected' }) { continue }

                $rule = $null
                if ($null -ne $result.ruleIndex -and $result.ruleIndex -ge 0 -and $result.ruleIndex -lt $rules.Count) {
                    $rule = $rules[$result.ruleIndex]
                }
                elseif ($result.ruleId) {
                    $rule = $rules | Where-Object { $_.id -eq $result.ruleId } | Select-Object -First 1
                }
                $ruleId = $result.ruleId ?? $rule.id

                $severity = "$($result.properties.severity)".Trim()
                if (!$severity) { $severity = $rule.properties.severity }
                $standardSeverity = $severities | Where-Object { $_ -eq "$severity".Trim() }
                if (!$standardSeverity) {
                    throw "The issue from the rule '$ruleId' in '$($file.FullName)' has the severity '$severity'. Each issue must have the severity Critical, High, Medium, Low or Informational, in 'properties.severity'."
                }

                $location = $result.locations | Select-Object -First 1
                $uri = $location.physicalLocation.artifactLocation.uri
                $line = $location.physicalLocation.region.startLine
                [pscustomobject]@{
                    RuleId = $ruleId
                    Severity = $standardSeverity
                    Message = $result.message.text ?? $rule.shortDescription.text
                    Location = $uri ? ($line ? "$($uri):$line" : $uri) : $null
                    File = $file.FullName
                }
            }
        }
    }
    $issues = @($issues | Sort-Object { $severities.IndexOf($_.Severity) })

    $counts = [ordered]@{}
    foreach ($severity in $severities) {
        $counts[$severity] = @($issues | Where-Object Severity -eq $severity).Count
    }

    $failures = @(
        if ($FailOnSeverity -ne 'None') {
            $failingSeverities = $severities[0..$severities.IndexOf($FailOnSeverity)]
            $failingCount = @($issues | Where-Object Severity -in $failingSeverities).Count
            if ($failingCount -gt 0) {
                $severityText = $FailOnSeverity -eq 'Critical' ? 'Critical' : "$FailOnSeverity or higher"
                "Found $failingCount $($failingCount -eq 1 ? 'issue' : 'issues') of $severityText severity."
            }
        }
        if ($null -ne $MaxIssues -and $issues.Count -gt $MaxIssues) {
            "Found $($issues.Count) issues, more than the limit of $MaxIssues."
        }
    )

    [pscustomobject]@{
        Passed = $failures.Count -eq 0
        Failures = $failures
        IssueCount = $issues.Count
        Counts = $counts
        Issues = $issues
    }
}
