# <copyright file="checker.tasks.Tests.ps1" company="Endjin Limited">
# Copyright (c) Endjin Limited. All rights reserved.
# </copyright>

BeforeAll {
    # Stand-in for the InvokeBuild 'task' command, which records each task's condition and jobs
    $script:tasks = @{}
    function Add-TestTask {
        param (
            [Parameter(Position = 0)] [string] $Name,
            [Parameter(Position = 1)] [object[]] $Jobs,
            [scriptblock] $If,
            [string[]] $After
        )
        $script:tasks[$Name] = @{ If = $If; Jobs = $Jobs; After = $After }
    }

    # Stand-in for the InvokeBuild 'property' command
    function Get-TestProperty {
        param ($Name, $Default)
        $Default
    }

    # InvokeBuild defines 'task' and 'property' as aliases when these tests run as part of a build.
    # Aliases take precedence over functions, so use local aliases to replace them.
    Set-Alias -Name task -Value Add-TestTask -Scope Local
    Set-Alias -Name property -Value Get-TestProperty -Scope Local

    function Write-Build { param ($Color, $Text) }

    $functionsPath = Join-Path $PSScriptRoot '../functions'
    . (Join-Path $functionsPath '_invokePac.ps1')
    . (Join-Path $functionsPath 'Invoke-DataverseSolutionChecker.ps1')
    . (Join-Path $functionsPath 'Test-SolutionCheckerResult.ps1')

    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    $checkerTask = $script:tasks['runSolutionChecker']
    $settingsAction, $checkAction = $checkerTask.Jobs | Where-Object { $_ -is [scriptblock] }

    # Runs the task's jobs in order. 'connectPowerPlatform' is a dependency, which InvokeBuild runs between them.
    function Invoke-CheckerTask {
        . $settingsAction
        . $checkAction
    }

    # Stand-in for 'pac solution check', which writes a SARIF file with one issue of each severity in $script:issueSeverities
    function Write-CheckerResults {
        param ([string[]] $Arguments)
        $folder = $Arguments[[array]::IndexOf($Arguments, '--outputDirectory') + 1]
        $results = @($script:issueSeverities | ForEach-Object {
            @{ ruleId = 'web-use-strict-mode'; message = @{ text = "A $_ issue" }; properties = @{ severity = $_ } }
        })
        $sarif = @{ version = '2.1.0'; runs = @(@{ tool = @{ driver = @{ name = 'PowerAppsChecker' } }; results = $results }) }
        Set-Content -Path (Join-Path $folder 'results.sarif') -Value ($sarif | ConvertTo-Json -Depth 20)
    }
}

Describe 'runSolutionChecker' {

    BeforeEach {
        $here = Join-Path $TestDrive ([guid]::NewGuid())
        New-Item -ItemType Directory -Path $here | Out-Null
        $PackagesDir = Join-Path $here '_packages'
        $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' })
        $SkipSolutionPacking = $false

        # The packages that 'packSolutions' records
        function New-TestPackage {
            param ([string] $Name = 'MySolution', [string] $PackageType = 'Unmanaged')
            $path = Join-Path $PackagesDir 'powerplatform' $Name "$($Name)_1.2.3.4_$PackageType.zip"
            New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
            Set-Content -Path $path -Value 'zip'
            @{ Name = $Name; Version = '1.2.3.4'; PackageType = $PackageType; Path = $path }
        }
        $script:PowerPlatformSolutionPackages = @(New-TestPackage)
        $script:PowerPlatformSolutionCheckerResults = $null
        $script:issueSeverities = @()

        # Load the defaults, then switch the task on
        Remove-Variable -Name SkipSolutionChecker, SolutionCheckerEnvironmentUrl, SolutionCheckerRuleSet, SolutionCheckerGeo, SolutionCheckerFailOnSeverity, SolutionCheckerMaxIssues, SolutionCheckerRuleOverridesPath, SolutionCheckerExcludedFiles -ErrorAction Ignore
        . (Join-Path $PSScriptRoot 'checker.properties.ps1')
        $SkipSolutionChecker = $false

        Mock _invokePac { Write-CheckerResults -Arguments $Arguments }
        Mock Write-Warning {}
    }

    Context 'Configuration' {
        It 'should run in the Analysis stage, and sign in between checking the settings and running the checker' {
            $checkerTask.After | Should -Be @('AnalysisCore')
            $checkerTask.Jobs.Count | Should -Be 3
            $checkerTask.Jobs[0] | Should -BeOfType [scriptblock]
            $checkerTask.Jobs[1] | Should -Be 'connectPowerPlatform'
            $checkerTask.Jobs[2] | Should -BeOfType [scriptblock]
        }

        It 'should have the documented defaults' {
            Remove-Variable -Name SkipSolutionChecker -ErrorAction Ignore
            . (Join-Path $PSScriptRoot 'checker.properties.ps1')

            $SkipSolutionChecker | Should -BeTrue
            $SolutionCheckerEnvironmentUrl | Should -Be ''
            $SolutionCheckerRuleSet | Should -Be 'Solution Checker'
            $SolutionCheckerGeo | Should -Be ''
            $SolutionCheckerFailOnSeverity | Should -Be 'High'
            $SolutionCheckerMaxIssues | Should -Be ''
            $SolutionCheckerRuleOverridesPath | Should -Be ''
            @($SolutionCheckerExcludedFiles).Count | Should -Be 0
        }
    }

    Context 'Deciding whether to run' {
        It 'should run when it is switched on and the build packed solutions' {
            & $checkerTask.If | Should -BeTrue
        }

        It 'should not run by default' {
            $SkipSolutionChecker = $true

            & $checkerTask.If | Should -BeFalse
        }

        It 'should not run, or warn, when SkipSolutionPacking is true' {
            $SkipSolutionPacking = $true

            & $checkerTask.If | Should -BeFalse
            Should -Invoke Write-Warning -Exactly -Times 0
        }

        It 'should not run, or warn, when there are no solutions' {
            $PowerPlatformSolutions = @()

            & $checkerTask.If | Should -BeFalse
            Should -Invoke Write-Warning -Exactly -Times 0
        }

        It 'should not run, and warn, when the build packed no solutions' {
            $script:PowerPlatformSolutionPackages = $null

            & $checkerTask.If | Should -BeFalse
            Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like '*nothing to check*' }
        }
    }

    Context 'Checking the settings' {
        It "should reject the setting <name> '<value>', before it signs in" -ForEach @(
            @{ Name = 'SolutionCheckerFailOnSeverity'; Value = 'Severe'; Message = "*'SolutionCheckerFailOnSeverity' is 'Severe'*" }
            @{ Name = 'SolutionCheckerMaxIssues'; Value = '-1'; Message = "*'SolutionCheckerMaxIssues' is '-1'*" }
            @{ Name = 'SolutionCheckerMaxIssues'; Value = 'ten'; Message = "*'SolutionCheckerMaxIssues' is 'ten'*" }
            @{ Name = 'SolutionCheckerRuleOverridesPath'; Value = 'missing.json'; Message = "*missing.json', from 'SolutionCheckerRuleOverridesPath', doesn't exist*" }
        ) {
            Set-Variable -Name $Name -Value $Value

            { . $settingsAction } | Should -Throw $Message
        }

        It 'should accept settings in any case and with spaces, and resolve the rule overrides path from the repository root' {
            $SolutionCheckerFailOnSeverity = ' medium '
            $SolutionCheckerMaxIssues = ' 5 '
            $SolutionCheckerRuleOverridesPath = 'ruleOverrides.json '
            Set-Content -Path (Join-Path $here 'ruleOverrides.json') -Value '[]'

            . $settingsAction

            $script:SolutionCheckerSettings.FailOnSeverity | Should -BeExactly 'Medium'
            $script:SolutionCheckerSettings.MaxIssues | Should -Be 5
            $script:SolutionCheckerSettings.RuleOverridesPath | Should -Be (Join-Path $here 'ruleOverrides.json')
        }

        It 'should split excluded files given as one string, or as a list' -ForEach @(
            @{ Value = 'a.js, b/*.js,' }
            @{ Value = @('a.js', ' b/*.js ') }
        ) {
            $SolutionCheckerExcludedFiles = $Value

            . $settingsAction

            $script:SolutionCheckerSettings.ExcludedFiles | Should -Be @('a.js', 'b/*.js')
        }
    }

    Context 'Running the checker' {
        It 'should check each solution once, from its unmanaged zip, with the settings' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage -PackageType Managed
                New-TestPackage -PackageType Unmanaged
                New-TestPackage -Name 'Other' -PackageType Managed
            )
            $SolutionCheckerEnvironmentUrl = 'https://contoso-dev.crm.dynamics.com'
            $SolutionCheckerGeo = 'Europe'
            $SolutionCheckerExcludedFiles = 'a.js'

            Invoke-CheckerTask

            Should -Invoke _invokePac -Exactly -Times 2
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                ($Arguments -join ' ') -eq "solution check --path $(Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.4_Unmanaged.zip') --outputDirectory $(Join-Path $PackagesDir 'solutionchecker/MySolution') --environment https://contoso-dev.crm.dynamics.com --ruleSet Solution Checker --geo Europe --excludedFiles a.js"
            }
            Should -Invoke _invokePac -Exactly -Times 1 -ParameterFilter {
                $Arguments[3] -like '*Other_1.2.3.4_Managed.zip'
            }
        }

        It 'should record the result of each solution' {
            $script:issueSeverities = @('Medium', 'Low')

            Invoke-CheckerTask

            $script:PowerPlatformSolutionCheckerResults['MySolution'].Passed | Should -BeTrue
            $script:PowerPlatformSolutionCheckerResults['MySolution'].IssueCount | Should -Be 2
        }

        It 'should replace the results of an earlier build' {
            $earlier = Join-Path $PackagesDir 'solutionchecker/Removed/old.sarif'
            New-Item -ItemType Directory -Path (Split-Path $earlier) -Force | Out-Null
            Set-Content -Path $earlier -Value '{}'

            Invoke-CheckerTask

            $earlier | Should -Not -Exist
        }

        It 'should fail the build when an issue has the severity <failOn> or higher' -ForEach @(
            @{ FailOn = 'High'; Severities = @('Critical') }
            @{ FailOn = 'Medium'; Severities = @('Medium', 'Low') }
        ) {
            $SolutionCheckerFailOnSeverity = $FailOn
            $script:issueSeverities = $Severities

            { Invoke-CheckerTask } | Should -Throw "*exceed the thresholds*The solution 'MySolution': Found 1 issue of $FailOn or higher severity.*The SARIF files are in*"
        }

        It 'should fail the build when there are more issues than SolutionCheckerMaxIssues' {
            $SolutionCheckerFailOnSeverity = 'None'
            $SolutionCheckerMaxIssues = '1'
            $script:issueSeverities = @('Low', 'Informational')

            { Invoke-CheckerTask } | Should -Throw '*Found 2 issues, more than the limit of 1.*'
        }

        It 'should check every solution before it fails the build, and list each one that failed' {
            $script:PowerPlatformSolutionPackages = @(New-TestPackage -Name 'First'; New-TestPackage -Name 'Second')
            $script:issueSeverities = @('High')

            { Invoke-CheckerTask } | Should -Throw "*The solution 'First'*The solution 'Second'*"
            Should -Invoke _invokePac -Exactly -Times 2
            $script:PowerPlatformSolutionCheckerResults.Keys | Should -HaveCount 2
        }

        It 'should pass when the issues are below the thresholds' {
            $script:issueSeverities = @('Medium', 'Low', 'Informational')

            { Invoke-CheckerTask } | Should -Not -Throw
        }

        It 'should write each issue at or above the threshold to the log' {
            Mock Write-Build {}
            $SolutionCheckerFailOnSeverity = 'Medium'
            $script:issueSeverities = @('Medium', 'Low')

            { Invoke-CheckerTask } | Should -Throw

            Should -Invoke Write-Build -Exactly -Times 1 -ParameterFilter { $Text -like '*Medium: web-use-strict-mode at an unknown location. A Medium issue' }
            Should -Invoke Write-Build -Exactly -Times 0 -ParameterFilter { $Text -like '*A Low issue' }
            Should -Invoke Write-Build -Exactly -Times 1 -ParameterFilter { $Color -eq 'Red' -and $Text -like "*'MySolution' failed*Critical 0, High 0, Medium 1, Low 1, Informational 0*" }
        }

        It 'should write every issue to the log when there are more than SolutionCheckerMaxIssues' {
            Mock Write-Build {}
            $SolutionCheckerFailOnSeverity = 'None'
            $SolutionCheckerMaxIssues = '1'
            $script:issueSeverities = @('Low', 'Informational')

            { Invoke-CheckerTask } | Should -Throw

            Should -Invoke Write-Build -Exactly -Times 1 -ParameterFilter { $Text -like '*Low: web-use-strict-mode*' }
            Should -Invoke Write-Build -Exactly -Times 1 -ParameterFilter { $Text -like '*Informational: web-use-strict-mode*' }
        }
    }
}
