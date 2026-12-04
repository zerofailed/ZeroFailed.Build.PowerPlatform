# <copyright file="solution.tasks.Tests.ps1" company="Endjin Limited">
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

    # The real functions, so that the tests cover the staged copy end to end
    $functionsPath = Join-Path $PSScriptRoot '../functions'
    . (Join-Path $functionsPath '_resolveSolutionXmlPath.ps1')
    . (Join-Path $functionsPath 'Get-DataverseSolutionVersion.ps1')
    . (Join-Path $functionsPath 'Set-DataverseSolutionVersion.ps1')

    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    $taskDefinition = $script:tasks['setSolutionVersion']
    $taskCondition = $taskDefinition.If
    $taskAction = $taskDefinition.Jobs | Where-Object { $_ -is [scriptblock] }
}

Describe 'setSolutionVersion' {

    BeforeEach {
        # A repository with one solution project, including build output that the staged copy must leave out
        $here = Join-Path $TestDrive ([guid]::NewGuid())
        $solutionPath = Join-Path $here 'solutions/MySolution'
        New-Item -ItemType Directory -Path (Join-Path $solutionPath 'src/Other'), (Join-Path $solutionPath 'bin/Debug') -Force | Out-Null
        Set-Content -Path (Join-Path $solutionPath 'src/Other/Solution.xml') -Value @'
<?xml version="1.0" encoding="utf-8"?>
<ImportExportXml version="9.1.0.643">
  <SolutionManifest>
    <UniqueName>MySolution</UniqueName>
    <Version>1.0</Version>
  </SolutionManifest>
</ImportExportXml>
'@
        Set-Content -Path (Join-Path $solutionPath 'bin/Debug/MySolution.zip') -Value 'build output'

        $GitVersion = @{ Major = 1; Minor = 2; Patch = 3; CommitsSinceVersionSource = 45 }
        $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' })
        $PowerPlatformStagingDir = '_staging'
        $SkipSolutionVersioning = $false
        $SolutionVersionFormat = { "{0}.{1}.{2}.{3}" -f $GitVersion.Major, $GitVersion.Minor, $GitVersion.Patch, $GitVersion.CommitsSinceVersionSource }
    }

    Context 'Task definition' {
        It 'should run after VersionCore, and after GitVersion' {
            $taskDefinition.After | Should -Be 'VersionCore'
            $taskDefinition.Jobs | Should -Contain 'GitVersion'
        }

        It 'should run when solutions are configured' {
            & $taskCondition | Should -BeTrue
        }

        It 'should not run when no solutions are configured' {
            $PowerPlatformSolutions = @()

            & $taskCondition | Should -BeFalse
        }

        It 'should not run when SkipSolutionVersioning is true' {
            $SkipSolutionVersioning = $true

            & $taskCondition | Should -BeFalse
        }
    }

    Context 'With the default version format' {
        It 'should set the GitVersion-based version in the staged copy' {
            & $taskAction

            Get-DataverseSolutionVersion -Path (Join-Path $here '_staging/MySolution') | Should -Be ([version]'1.2.3.45')
        }

        It 'should leave the source unchanged' {
            & $taskAction

            Get-DataverseSolutionVersion -Path $solutionPath | Should -Be ([version]'1.0')
        }

        It 'should leave out the build output of the solution project' {
            & $taskAction

            Join-Path $here '_staging/MySolution/bin' | Should -Not -Exist
        }

        It 'should replace an earlier staged copy' {
            $stalePath = Join-Path $here '_staging/MySolution/stale.txt'
            New-Item -ItemType Directory -Path (Split-Path $stalePath) -Force | Out-Null
            Set-Content -Path $stalePath -Value 'from an earlier build'

            & $taskAction

            $stalePath | Should -Not -Exist
        }

        It 'should record the version for later tasks' {
            & $taskAction

            $script:PowerPlatformSolutionVersion | Should -Be '1.2.3.45'
        }
    }

    Context 'With a custom version format' {
        It 'should use a fixed string' {
            $SolutionVersionFormat = '2.0.0.7'

            & $taskAction

            Get-DataverseSolutionVersion -Path (Join-Path $here '_staging/MySolution') | Should -Be ([version]'2.0.0.7')
        }

        It 'should name the solution and the version when the format gives a version that is not valid' {
            $SolutionVersionFormat = { '1.0.202612021530.0' }

            { & $taskAction } | Should -Throw "*solution 'MySolution' to '1.0.202612021530.0'*The part '202612021530' isn't*"
        }
    }

    Context 'With a solution that is not configured correctly' {
        It 'should throw when a solution has no SourcePath' {
            $PowerPlatformSolutions = @(@{ Name = 'MySolution' })

            { & $taskAction } | Should -Throw "*must have a 'Name' and a 'SourcePath'*"
        }
    }
}
