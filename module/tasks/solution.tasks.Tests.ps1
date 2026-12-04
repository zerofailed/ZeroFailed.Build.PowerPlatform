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
    . (Join-Path $functionsPath 'Invoke-DataverseSolutionPack.ps1')
    . (Join-Path $functionsPath '_assertValidSolutions.ps1')
    . (Join-Path $functionsPath '_assertSeparatePaths.ps1')
    . (Join-Path $functionsPath '_getSolutionPackFolder.ps1')

    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    $packTask = $script:tasks['packSolutions']
    $packCondition = $packTask.If
    $packAction = $packTask.Jobs | Where-Object { $_ -is [scriptblock] }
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
        It 'should record the version as it is in the files, without leading zeros or spaces' {
            $SolutionVersionFormat = ' 01.02.003.4 '

            & $taskAction

            $script:PowerPlatformSolutionVersion | Should -BeExactly '1.2.3.4'
        }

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
        It 'should throw, and keep the source, when the staged copy is the source' {
            $PowerPlatformStagingDir = 'solutions'

            { & $taskAction } | Should -Throw "*can't be the same folder as a solution's source, or contain it, or be inside it*"
            Join-Path $solutionPath 'src/Other/Solution.xml' | Should -Exist
        }

        It "should throw, and keep the source, when the staged copy is another solution's source" {
            $PowerPlatformStagingDir = 'solutions'
            $PowerPlatformSolutions = @(
                @{ Name = 'MySolution'; SourcePath = 'other/Sales' }
                @{ Name = 'Sales'; SourcePath = 'solutions/MySolution' }
            )

            { & $taskAction } | Should -Throw "*staged copy of the solution 'MySolution' can't be the same folder as a solution's source*"
            Join-Path $solutionPath 'src/Other/Solution.xml' | Should -Exist
        }

        It "should throw when the staging folder is '<stagingDir>', the repository root or a folder that holds it" -ForEach @(
            @{ StagingDir = '.' }
            @{ StagingDir = '..' }
        ) {
            $PowerPlatformStagingDir = $StagingDir

            { & $taskAction } | Should -Throw "*can't be the repository root, or a folder that holds it*"
            Join-Path $solutionPath 'src/Other/Solution.xml' | Should -Exist
        }

        It 'should throw when a solution name is not a plain folder name' {
            $PowerPlatformSolutions = @(@{ Name = '..'; SourcePath = 'solutions/MySolution' })

            { & $taskAction } | Should -Throw "*isn't a valid folder name*"
        }

        It 'should throw when two solutions have the same name' {
            $PowerPlatformSolutions = @(
                @{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' }
                @{ Name = 'MySolution'; SourcePath = 'solutions/Copy' }
            )

            { & $taskAction } | Should -Throw "*must have a different 'Name'*MySolution*"
        }

        It 'should throw when a solution has no SourcePath' {
            $PowerPlatformSolutions = @(@{ Name = 'MySolution' })

            { & $taskAction } | Should -Throw "*must have a 'Name' and a 'SourcePath'*"
        }
    }
}

Describe 'packSolutions' {

    BeforeEach {
        # A repository with one solution, its source at version 1.0, and a staged copy at version 1.2.3.45
        $here = Join-Path $TestDrive ([guid]::NewGuid())
        foreach ($folder in @{ Path = 'solutions/MySolution'; Version = '1.0' }, @{ Path = '_staging/MySolution'; Version = '1.2.3.45' }) {
            $otherFolder = Join-Path $here $folder.Path 'Other'
            New-Item -ItemType Directory -Path $otherFolder -Force | Out-Null
            Set-Content -Path (Join-Path $otherFolder 'Solution.xml') -Value "<ImportExportXml><SolutionManifest><Version>$($folder.Version)</Version><Managed>2</Managed></SolutionManifest></ImportExportXml>"
        }

        $PackagesDir = Join-Path $here '_packages'
        $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' })
        $PowerPlatformStagingDir = '_staging'
        $SkipSolutionPacking = $false
        $EnableManagedSolutionPacking = $false
        $script:PowerPlatformSolutionVersion = '1.2.3.45'
        $script:PowerPlatformSolutionPackages = $null

        # Stand-in for packing, which creates the zip file
        Mock Invoke-DataverseSolutionPack {
            New-Item -ItemType Directory -Path (Split-Path $OutputPath) -Force | Out-Null
            Set-Content -Path $OutputPath -Value 'zip'
            Get-Item $OutputPath
        }
    }

    Context 'Task definition' {
        It 'should run after BuildCore' {
            $packTask.After | Should -Be 'BuildCore'
        }

        It 'should run when solutions are configured' {
            & $packCondition | Should -BeTrue
        }

        It 'should not run when no solutions are configured' {
            $PowerPlatformSolutions = @()

            & $packCondition | Should -BeFalse
        }

        It 'should not run when SkipSolutionPacking is true' {
            $SkipSolutionPacking = $true

            & $packCondition | Should -BeFalse
        }
    }

    Context 'Packing' {
        It 'should pack the staged copy as Unmanaged by default, named with the version and the package type' {
            & $packAction

            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter {
                $SourcePath -eq (Join-Path $here '_staging/MySolution') -and
                $OutputPath -eq (Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.45_Unmanaged.zip') -and
                $PackageType -eq 'Unmanaged'
            }
        }

        It 'should pack the source when setSolutionVersion did not run' {
            $script:PowerPlatformSolutionVersion = $null

            & $packAction

            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter {
                $SourcePath -eq (Join-Path $here 'solutions/MySolution') -and
                $OutputPath -like '*MySolution_1.0_Unmanaged.zip'
            }
        }

        It 'should pack each package type when managed packing is enabled' {
            $EnableManagedSolutionPacking = $true
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution'; PackageTypes = @('Unmanaged', 'Managed') })

            & $packAction

            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter { $PackageType -eq 'Unmanaged' }
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter { $PackageType -eq 'Managed' }
        }

        It 'should remove zip files from earlier builds' {
            $oldZip = Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.44_Unmanaged.zip'
            New-Item -ItemType Directory -Path (Split-Path $oldZip) -Force | Out-Null
            Set-Content -Path $oldZip -Value 'from an earlier build'

            & $packAction

            $oldZip | Should -Not -Exist
        }

        It 'should use the standard spelling of a package type, and pack each type once' {
            $EnableManagedSolutionPacking = $true
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution'; PackageTypes = @('managed', 'Managed', 'UNMANAGED') })

            & $packAction

            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 2
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter { $PackageType -ceq 'Managed' -and $OutputPath -clike '*_Managed.zip' }
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 1 -ParameterFilter { $PackageType -ceq 'Unmanaged' -and $OutputPath -clike '*_Unmanaged.zip' }
            $script:PowerPlatformSolutionPackages.PackageType | Should -BeExactly @('Managed', 'Unmanaged')
        }

        It 'should remove the zip files of a solution that is no longer configured' {
            $oldZip = Join-Path $PackagesDir 'powerplatform/RemovedSolution/RemovedSolution_1.0.0.1_Unmanaged.zip'
            New-Item -ItemType Directory -Path (Split-Path $oldZip) -Force | Out-Null
            Set-Content -Path $oldZip -Value 'from an earlier build'

            & $packAction

            $oldZip | Should -Not -Exist
        }

        It 'should record each package for later tasks' {
            & $packAction

            $script:PowerPlatformSolutionPackages.Count | Should -Be 1
            $package = $script:PowerPlatformSolutionPackages[0]
            $package.Name | Should -Be 'MySolution'
            $package.Version | Should -Be '1.2.3.45'
            $package.PackageType | Should -Be 'Unmanaged'
            $package.Path | Should -Be (Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.45_Unmanaged.zip')
        }
    }

    Context 'With a solution that is not configured correctly' {
        It 'should refuse Managed while EnableManagedSolutionPacking is false' {
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution'; PackageTypes = @('Managed') })

            { & $packAction } | Should -Throw "*lists the package type 'Managed', but 'EnableManagedSolutionPacking' is false*"
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 0
        }

        It 'should refuse a package type that is not Unmanaged or Managed' {
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution'; PackageTypes = @('Both') })

            { & $packAction } | Should -Throw "*has the package type 'Both'*must be 'Unmanaged' or 'Managed'*"
        }

        It 'should throw before it removes anything, when a later solution is not configured correctly' {
            $oldZip = Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.44_Unmanaged.zip'
            New-Item -ItemType Directory -Path (Split-Path $oldZip) -Force | Out-Null
            Set-Content -Path $oldZip -Value 'from an earlier build'
            $PowerPlatformSolutions = @(
                @{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' }
                @{ Name = 'Other'; SourcePath = 'solutions/Other'; PackageTypes = @('Both') }
            )

            { & $packAction } | Should -Throw "*has the package type 'Both'*"
            $oldZip | Should -Exist
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 0
        }

        It 'should throw before it removes anything, when the packages folder holds a source to pack' {
            $script:PowerPlatformSolutionVersion = $null
            $sourceInPackages = Join-Path $PackagesDir 'powerplatform/src/MySolution'
            New-Item -ItemType Directory -Path (Join-Path $sourceInPackages 'Other') -Force | Out-Null
            Set-Content -Path (Join-Path $sourceInPackages 'Other/Solution.xml') -Value '<ImportExportXml><SolutionManifest><Version>1.0</Version><Managed>2</Managed></SolutionManifest></ImportExportXml>'
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = $sourceInPackages })

            { & $packAction } | Should -Throw "*packages folder can't hold the source*'MySolution'*"
            Join-Path $sourceInPackages 'Other/Solution.xml' | Should -Exist
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 0
        }

        It 'should throw before it removes anything, when a source cannot produce a package type' {
            $oldZip = Join-Path $PackagesDir 'powerplatform/MySolution/MySolution_1.2.3.44_Unmanaged.zip'
            New-Item -ItemType Directory -Path (Split-Path $oldZip) -Force | Out-Null
            Set-Content -Path $oldZip -Value 'from an earlier build'
            Set-Content -Path (Join-Path $here '_staging/MySolution/Other/Solution.xml') -Value '<ImportExportXml><SolutionManifest><Version>1.2.3.45</Version><Managed>0</Managed></SolutionManifest></ImportExportXml>'
            $EnableManagedSolutionPacking = $true
            $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution'; PackageTypes = @('Unmanaged', 'Managed') })

            { & $packAction } | Should -Throw "*as Managed, because its source was unpacked as Unmanaged only*"
            $oldZip | Should -Exist
            Should -Invoke Invoke-DataverseSolutionPack -Exactly -Times 0
        }

        It 'should throw when two solutions have the same name' {
            $PowerPlatformSolutions = @(
                @{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' }
                @{ Name = 'MySolution'; SourcePath = 'solutions/Copy' }
            )

            { & $packAction } | Should -Throw "*must have a different 'Name'*MySolution*"
        }

        It 'should throw when a solution has no SourcePath' {
            $PowerPlatformSolutions = @(@{ Name = 'MySolution' })

            { & $packAction } | Should -Throw "*must have a 'Name' and a 'SourcePath'*"
        }
    }
}
