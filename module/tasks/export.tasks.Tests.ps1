# <copyright file="export.tasks.Tests.ps1" company="Endjin Limited">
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
    . (Join-Path $functionsPath '_assertValidSolutions.ps1')
    . (Join-Path $functionsPath '_assertSeparatePaths.ps1')
    . (Join-Path $functionsPath '_resolveSolutionXmlPath.ps1')
    . (Join-Path $functionsPath 'Get-DataverseSolutionVersion.ps1')
    . (Join-Path $functionsPath 'Export-DataverseSolutionSource.ps1')
    . (Join-Path $functionsPath '_resolveSolutionExportTarget.ps1')

    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    $exportTask = $script:tasks['exportSolution']
    $settingsAction, $exportAction = $exportTask.Jobs | Where-Object { $_ -is [scriptblock] }

    # Runs the task's jobs in order. 'connectPowerPlatform' is a dependency, which InvokeBuild runs between them.
    function Invoke-ExportTask {
        . $settingsAction
        . $exportAction
    }

    function New-SolutionSource {
        param ([string] $Path, [string] $UniqueName = 'contoso_Products')
        New-Item -ItemType Directory -Path (Join-Path $Path 'Other') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $Path 'Other/Solution.xml') -Value "<ImportExportXml><SolutionManifest><UniqueName>$UniqueName</UniqueName><Version>1.0.0.7</Version></SolutionManifest></ImportExportXml>"
    }
}

Describe 'exportSolution' {

    BeforeEach {
        $here = Join-Path $TestDrive ([guid]::NewGuid())
        New-Item -ItemType Directory -Path $here | Out-Null
        $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products' })

        # Load the defaults, then set the environment
        Remove-Variable -Name PowerPlatformExportEnvironmentUrl, PowerPlatformExportPackageType, PowerPlatformExportCleanTarget, PowerPlatformExportInclude -ErrorAction Ignore
        . (Join-Path $PSScriptRoot 'export.properties.ps1')
        $PowerPlatformExportEnvironmentUrl = 'https://contoso-dev.crm.dynamics.com'

        # The export is mocked. It writes the source, as the real function would.
        Mock Export-DataverseSolutionSource {
            New-SolutionSource -Path $SourcePath -UniqueName $SolutionName
            Get-Item -LiteralPath $SourcePath
        }
    }

    Context 'Configuration' {
        It 'should run only when asked for, and sign in between checking the settings and exporting' {
            $exportTask.After | Should -BeNullOrEmpty
            $exportTask.If | Should -BeNullOrEmpty
            $exportTask.Jobs.Count | Should -Be 3
            $exportTask.Jobs[0] | Should -BeOfType [scriptblock]
            $exportTask.Jobs[1] | Should -Be 'connectPowerPlatform'
            $exportTask.Jobs[2] | Should -BeOfType [scriptblock]
        }

        It 'should have the documented defaults' {
            Remove-Variable -Name PowerPlatformExportEnvironmentUrl -ErrorAction Ignore
            . (Join-Path $PSScriptRoot 'export.properties.ps1')

            $PowerPlatformExportEnvironmentUrl | Should -Be ''
            $PowerPlatformExportPackageType | Should -Be 'Unmanaged'
            $PowerPlatformExportCleanTarget | Should -BeTrue
            @($PowerPlatformExportInclude).Count | Should -Be 0
        }
    }

    Context 'Checking the settings' {
        It 'should throw when there are no solutions' {
            $PowerPlatformSolutions = @()

            { . $settingsAction } | Should -Throw "*has no solutions to export*"
        }

        It 'should throw when a solution is not valid' {
            $PowerPlatformSolutions = @(@{ Name = 'Products' })

            { . $settingsAction } | Should -Throw "*must have a 'Name' and a 'SourcePath'*"
        }

        It 'should throw when the environment URL is <description>' -ForEach @(
            @{ Description = 'empty'; Value = '' }
            @{ Description = 'blank'; Value = '  ' }
        ) {
            $PowerPlatformExportEnvironmentUrl = $Value

            { . $settingsAction } | Should -Throw "*Set 'PowerPlatformExportEnvironmentUrl'*"
        }

        It "should reject the package type '<value>'" -ForEach @(
            @{ Value = 'Managed' }
            @{ Value = 'All' }
        ) {
            $PowerPlatformExportPackageType = $Value

            { . $settingsAction } | Should -Throw "*'PowerPlatformExportPackageType' is '$Value'. It must be Unmanaged or Both*"
        }

        It "should throw when a solution packs 'Managed' and the export is unmanaged only" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; PackageTypes = @('Unmanaged', 'managed') })

            { . $settingsAction } | Should -Throw "*lists the package type 'Managed'*Set 'PowerPlatformExportPackageType' to Both*"
        }

        It 'should throw when a source is the repository root, or holds it' -ForEach @(
            @{ SourcePath = '.' }
            @{ SourcePath = '..' }
        ) {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = $SourcePath })

            { . $settingsAction } | Should -Throw "*can't be the repository root, or a folder that holds it*"
        }

        It 'should throw when two solutions share a source folder, or one is inside the other' -ForEach @(
            @{ Second = 'solutions/Products' }
            @{ Second = 'solutions/Products/Inner' }
        ) {
            $PowerPlatformSolutions = @(
                @{ Name = 'Products'; SourcePath = 'solutions/Products' }
                @{ Name = 'Other'; SourcePath = $Second }
            )

            { . $settingsAction } | Should -Throw "*'Products' and 'Other' can't share a source folder*"
        }

        It "should reject an invalid unique name, before it signs in" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = 'contoso/Products' })

            { . $settingsAction } | Should -Throw "*'contoso/Products' isn't a valid unique name*"
        }

        It 'should check every source folder before it exports any solution' {
            $PowerPlatformSolutions = @(
                @{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = 'contoso_Products' }
                @{ Name = 'Orders'; SourcePath = 'solutions/Orders'; UniqueName = 'contoso_Orders' }
            )
            New-Item -ItemType Directory -Path (Join-Path $here 'solutions/Orders') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $here 'solutions/Orders/README.md') -Value 'mine'

            { Invoke-ExportTask } | Should -Throw "*isn't empty, and has no 'Other/Solution.xml'*"
            Should -Invoke Export-DataverseSolutionSource -Exactly -Times 0
        }

        It 'should accept the package type in any case, and split the settings to include' {
            $PowerPlatformExportPackageType = ' both '
            $PowerPlatformExportInclude = 'autonumbering, calendar,'

            . $settingsAction

            $script:PowerPlatformExportPlan.PackageType | Should -BeExactly 'Both'
            $script:PowerPlatformExportPlan.Include | Should -Be @('autonumbering', 'calendar')
        }
    }

    Context 'Choosing the unique name' {
        It "should use the solution's UniqueName" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = 'contoso_Configured' })

            . $settingsAction

            $script:PowerPlatformExportPlan.Exports[0].UniqueName | Should -Be 'contoso_Configured'
        }

        It "should refuse a UniqueName that differs from the solution in the source, before it signs in" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = 'contoso_Configured' })
            New-SolutionSource -Path (Join-Path $here 'solutions/Products') -UniqueName 'contoso_InSource'

            { . $settingsAction } | Should -Throw "*holds the solution 'contoso_InSource', not 'contoso_Configured'*"
        }

        It 'should use the unique name in the current source, in either layout' -ForEach @(
            @{ Layout = '' }
            @{ Layout = 'src' }
        ) {
            New-SolutionSource -Path (Join-Path $here 'solutions/Products' $Layout) -UniqueName 'contoso_InSource'

            . $settingsAction

            $script:PowerPlatformExportPlan.Exports[0].UniqueName | Should -Be 'contoso_InSource'
        }

        It "should use the source's unique name when UniqueName is blank" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = '  ' })
            New-SolutionSource -Path (Join-Path $here 'solutions/Products') -UniqueName 'contoso_InSource'

            . $settingsAction

            $script:PowerPlatformExportPlan.Exports[0].UniqueName | Should -Be 'contoso_InSource'
        }

        It "should trim the configured UniqueName" {
            $PowerPlatformSolutions = @(@{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = ' contoso_Products ' })

            . $settingsAction

            $script:PowerPlatformExportPlan.Exports[0].UniqueName | Should -Be 'contoso_Products'
        }

        It "should use the solution's Name when there is no source yet" {
            . $settingsAction

            $script:PowerPlatformExportPlan.Exports[0].UniqueName | Should -Be 'Products'
        }
    }

    Context 'Exporting' {
        It 'should export each solution into its source, with the settings' {
            $PowerPlatformSolutions = @(
                @{ Name = 'Products'; SourcePath = 'solutions/Products'; UniqueName = 'contoso_Products' }
                @{ Name = 'Orders'; SourcePath = (Join-Path $here 'solutions/Orders'); UniqueName = 'contoso_Orders' }
            )
            $PowerPlatformExportPackageType = 'Both'
            $PowerPlatformExportInclude = @('calendar')

            Invoke-ExportTask

            Should -Invoke Export-DataverseSolutionSource -Exactly -Times 2
            Should -Invoke Export-DataverseSolutionSource -Exactly -Times 1 -ParameterFilter {
                $SolutionName -eq 'contoso_Products' -and $SourcePath -eq (Join-Path $here 'solutions/Products') -and
                $EnvironmentUrl -eq 'https://contoso-dev.crm.dynamics.com' -and $PackageType -eq 'Both' -and
                "$Include" -eq 'calendar' -and $Clean
            }
            Should -Invoke Export-DataverseSolutionSource -Exactly -Times 1 -ParameterFilter {
                $SolutionName -eq 'contoso_Orders' -and $SourcePath -eq (Join-Path $here 'solutions/Orders')
            }
        }

        It 'should not clean the source when PowerPlatformExportCleanTarget is false' {
            $PowerPlatformExportCleanTarget = $false

            Invoke-ExportTask

            Should -Invoke Export-DataverseSolutionSource -Exactly -Times 1 -ParameterFilter { !$Clean }
        }

        It 'should write the version of each exported solution to the log' {
            Mock Write-Build {}

            Invoke-ExportTask

            Should -Invoke Write-Build -Exactly -Times 1 -ParameterFilter { $Text -like "Unpacked the solution 'Products' 1.0.0.7 into*" }
        }
    }
}
