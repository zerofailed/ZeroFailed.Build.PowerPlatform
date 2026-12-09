# <copyright file="Test-SolutionCheckerResult.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')

    # Writes a SARIF file in the shape that the Power Apps Checker service returns: one run, the rules in 'tool.driver.rules',
    # and the severity of each result in 'properties.severity'. Each issue is a hashtable that becomes a result.
    function New-SarifFile {
        param (
            [hashtable[]] $Issues = @(),
            [string] $Name = 'results.sarif',
            [object[]] $Rules = @(
                @{ id = 'meta-remove-dup-reg'; shortDescription = @{ text = 'Remove duplicate plug-in registrations' }; properties = @{ severity = 'High' } }
                @{ id = 'web-use-strict-mode'; shortDescription = @{ text = 'Use strict mode' }; properties = @{ severity = 'Medium' } }
            )
        )
        $sarif = @{
            version = '2.1.0'
            runs = @(
                @{
                    tool = @{ driver = @{ name = 'PowerAppsChecker'; rules = $Rules } }
                    results = @($Issues)
                }
            )
        }
        $path = Join-Path $TestDrive $Name
        New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
        Set-Content -LiteralPath $path -Value ($sarif | ConvertTo-Json -Depth 20)
        $path
    }

    function New-Issue {
        param ([string] $Severity, [string] $RuleId = 'web-use-strict-mode', [string] $Message = 'Use strict mode in scripts.')
        @{
            ruleId = $RuleId
            message = @{ text = $Message }
            locations = @(@{ physicalLocation = @{ artifactLocation = @{ uri = 'WebResources/contoso_script.js' }; region = @{ startLine = 12 } } })
            properties = @{ severity = $Severity }
        }
    }
}

Describe 'Test-SolutionCheckerResult' {

    Context 'Counting issues' {
        It 'should count the issues of each severity, from Critical to Informational' {
            $path = New-SarifFile -Issues @(
                New-Issue -Severity Low
                New-Issue -Severity Medium
                New-Issue -Severity Low
                New-Issue -Severity Informational
            )

            $result = Test-SolutionCheckerResult -Path $path

            $result.IssueCount | Should -Be 4
            @($result.Counts.Keys) | Should -Be @('Critical', 'High', 'Medium', 'Low', 'Informational')
            @($result.Counts.Values) | Should -Be @(0, 0, 1, 2, 1)
        }

        It 'should list each issue, from the highest severity' {
            $path = New-SarifFile -Issues @(
                New-Issue -Severity Low -Message 'Low issue'
                New-Issue -Severity Critical -RuleId 'meta-remove-dup-reg' -Message 'Critical issue'
            )

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            $result.Issues[0].Severity | Should -Be 'Critical'
            $result.Issues[0].RuleId | Should -Be 'meta-remove-dup-reg'
            $result.Issues[0].Message | Should -Be 'Critical issue'
            $result.Issues[0].Location | Should -Be 'WebResources/contoso_script.js:12'
            $result.Issues[0].File | Should -Be $path
            $result.Issues[1].Severity | Should -Be 'Low'
        }

        It 'should pass, with no issues, when the SARIF file has no results' {
            $path = New-SarifFile

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity Informational -MaxIssues 0

            $result.Passed | Should -BeTrue
            $result.IssueCount | Should -Be 0
            $result.Failures | Should -BeNullOrEmpty
        }

        It 'should accept a severity in any case, with spaces' {
            $path = New-SarifFile -Issues @(New-Issue -Severity ' high ')

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            $result.Issues[0].Severity | Should -BeExactly 'High'
        }

        It "should take the severity from the result's rule, by index or by ID, when the result has none" {
            $byIndex = New-Issue -Severity 'x'
            $byIndex.Remove('properties')
            $byIndex.Remove('ruleId')
            $byIndex.ruleIndex = 0
            $byId = New-Issue -Severity 'x' -RuleId 'web-use-strict-mode'
            $byId.Remove('properties')
            $path = New-SarifFile -Issues @($byIndex, $byId)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            @($result.Issues.Severity) | Should -Be @('High', 'Medium')
            $result.Issues[0].RuleId | Should -Be 'meta-remove-dup-reg'
        }

        It 'should take the severity from the rule when the result has an empty one' {
            $path = New-SarifFile -Issues @(New-Issue -Severity ' ' -RuleId 'meta-remove-dup-reg')

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            $result.Issues[0].Severity | Should -Be 'High'
        }

        It 'should skip results that are not failures, and results with a suppression in effect' {
            $passed = New-Issue -Severity 'x'
            $passed.kind = 'pass'
            $accepted = New-Issue -Severity High
            $accepted.suppressions = @(@{ kind = 'external'; status = 'accepted' })
            $withoutStatus = New-Issue -Severity High
            $withoutStatus.suppressions = @(@{ kind = 'inSource' })
            $rejected = New-Issue -Severity Low -Message 'Suppression rejected'
            $rejected.suppressions = @(@{ kind = 'external'; status = 'rejected' })
            $failed = New-Issue -Severity Low -Message 'Kind fail'
            $failed.kind = 'fail'
            $path = New-SarifFile -Issues @($passed, $accepted, $withoutStatus, $rejected, $failed)

            $result = Test-SolutionCheckerResult -Path $path

            $result.Passed | Should -BeTrue
            @($result.Issues.Message) | Should -Be @('Suppression rejected', 'Kind fail')
        }

        It "should use the rule's description when the result has no message" {
            $issue = New-Issue -Severity Medium
            $issue.Remove('message')
            $path = New-SarifFile -Issues @($issue)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            $result.Issues[0].Message | Should -Be 'Use strict mode'
        }

        It 'should give the location without a line, or no location, when the result has less' {
            $withoutLine = New-Issue -Severity Low
            $withoutLine.locations[0].physicalLocation.Remove('region')
            $withoutLocation = New-Issue -Severity Low
            $withoutLocation.Remove('locations')
            $path = New-SarifFile -Issues @($withoutLine, $withoutLocation)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity None

            $result.Issues[0].Location | Should -Be 'WebResources/contoso_script.js'
            $result.Issues[1].Location | Should -BeNullOrEmpty
        }
    }

    Context 'Reading files and folders' {
        It 'should read every SARIF file in a folder and its subfolders, with the extension in any case' {
            $folder = Join-Path $TestDrive ([guid]::NewGuid())
            New-SarifFile -Name "$(Split-Path $folder -Leaf)/a.sarif" -Issues @(New-Issue -Severity Low) | Out-Null
            New-SarifFile -Name "$(Split-Path $folder -Leaf)/results/b.SARIF" -Issues @(New-Issue -Severity Low) | Out-Null
            Set-Content -Path (Join-Path $folder 'summary.md') -Value 'not SARIF'

            $result = Test-SolutionCheckerResult -Path $folder

            $result.IssueCount | Should -Be 2
        }

        It 'should read files whose names differ only in case' -Skip:(!$IsLinux) {
            $folder = Join-Path $TestDrive ([guid]::NewGuid())
            New-SarifFile -Name "$(Split-Path $folder -Leaf)/results.sarif" -Issues @(New-Issue -Severity Low) | Out-Null
            New-SarifFile -Name "$(Split-Path $folder -Leaf)/Results.sarif" -Issues @(New-Issue -Severity Low) | Out-Null

            (Test-SolutionCheckerResult -Path $folder).IssueCount | Should -Be 2
        }

        It 'should read each file once when the paths overlap' {
            $folder = Join-Path $TestDrive ([guid]::NewGuid())
            $path = New-SarifFile -Name "$(Split-Path $folder -Leaf)/a.sarif" -Issues @(New-Issue -Severity Low)

            $result = Test-SolutionCheckerResult -Path $folder, $path

            $result.IssueCount | Should -Be 1
        }

        It 'should throw when a path does not exist' {
            { Test-SolutionCheckerResult -Path (Join-Path $TestDrive 'missing.sarif') } | Should -Throw "*missing.sarif' doesn't exist*"
        }

        It 'should throw when a folder has no SARIF files' {
            $folder = New-Item -ItemType Directory -Path (Join-Path $TestDrive ([guid]::NewGuid()))

            { Test-SolutionCheckerResult -Path $folder.FullName } | Should -Throw '*There are no SARIF files*'
        }

        It 'should throw when a file is not JSON' {
            $path = Join-Path $TestDrive 'broken.sarif'
            Set-Content -Path $path -Value '{ not json'

            { Test-SolutionCheckerResult -Path $path } | Should -Throw "*Couldn't read the SARIF file*broken.sarif*"
        }

        It 'should throw when the JSON has no runs' -ForEach @(
            @{ Json = '{ "version": "2.1.0" }' }
            @{ Json = '[1, 2]' }
        ) {
            $path = Join-Path $TestDrive 'norun.sarif'
            Set-Content -Path $path -Value $Json

            { Test-SolutionCheckerResult -Path $path } | Should -Throw "*isn't a SARIF file: it has no 'runs'*"
        }

        It 'should throw when an issue has no severity that it recognises' -ForEach @(
            @{ Severity = 'Severe' }
            @{ Severity = '' }
        ) {
            $path = New-SarifFile -Issues @(New-Issue -Severity $Severity -RuleId 'unknown-rule')

            { Test-SolutionCheckerResult -Path $path } | Should -Throw "*rule 'unknown-rule'*has the severity '$Severity'*"
        }
    }

    Context 'Applying the thresholds' {
        It 'should fail on <failOnSeverity> when the highest issue is <highest>' -ForEach @(
            @{ FailOnSeverity = 'Critical'; Highest = 'Critical'; Message = 'Found 1 issue of Critical severity.' }
            @{ FailOnSeverity = 'High'; Highest = 'Critical'; Message = 'Found 1 issue of High or higher severity.' }
            @{ FailOnSeverity = 'High'; Highest = 'High'; Message = 'Found 1 issue of High or higher severity.' }
            @{ FailOnSeverity = 'Informational'; Highest = 'Informational'; Message = 'Found 1 issue of Informational or higher severity.' }
        ) {
            $path = New-SarifFile -Issues @(New-Issue -Severity $Highest)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity $FailOnSeverity

            $result.Passed | Should -BeFalse
            $result.Failures | Should -Be @($Message)
        }

        It 'should pass on <failOnSeverity> when the highest issue is <highest>' -ForEach @(
            @{ FailOnSeverity = 'Critical'; Highest = 'High' }
            @{ FailOnSeverity = 'High'; Highest = 'Medium' }
            @{ FailOnSeverity = 'None'; Highest = 'Critical' }
        ) {
            $path = New-SarifFile -Issues @(New-Issue -Severity $Highest)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity $FailOnSeverity

            $result.Passed | Should -BeTrue
        }

        It 'should accept FailOnSeverity in any case' {
            $path = New-SarifFile -Issues @(New-Issue -Severity High; New-Issue -Severity Medium)

            $result = Test-SolutionCheckerResult -Path $path -FailOnSeverity medium

            $result.Failures | Should -Be @('Found 2 issues of Medium or higher severity.')
        }

        It 'should fail on High by default' {
            $path = New-SarifFile -Issues @(New-Issue -Severity High; New-Issue -Severity Critical)

            $result = Test-SolutionCheckerResult -Path $path

            $result.Failures | Should -Be @('Found 2 issues of High or higher severity.')
        }

        It 'should fail when there are more issues than MaxIssues, of any severity' {
            $path = New-SarifFile -Issues @(New-Issue -Severity Low; New-Issue -Severity Informational; New-Issue -Severity Low)

            $result = Test-SolutionCheckerResult -Path $path -MaxIssues 2

            $result.Passed | Should -BeFalse
            $result.Failures | Should -Be @('Found 3 issues, more than the limit of 2.')
        }

        It 'should pass when there are as many issues as MaxIssues' {
            $path = New-SarifFile -Issues @(New-Issue -Severity Low; New-Issue -Severity Low)

            (Test-SolutionCheckerResult -Path $path -MaxIssues 2).Passed | Should -BeTrue
        }

        It 'should give both failures when both thresholds are exceeded' {
            $path = New-SarifFile -Issues @(New-Issue -Severity High; New-Issue -Severity Low)

            $result = Test-SolutionCheckerResult -Path $path -MaxIssues 0

            $result.Failures | Should -Be @('Found 1 issue of High or higher severity.', 'Found 2 issues, more than the limit of 0.')
        }

        It 'should reject a negative MaxIssues' {
            $path = New-SarifFile

            { Test-SolutionCheckerResult -Path $path -MaxIssues -1 } | Should -Throw '*MaxIssues*'
        }
    }
}
