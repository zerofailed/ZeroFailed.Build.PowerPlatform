# <copyright file="package.tasks.Tests.ps1" company="Endjin Limited">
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
    . (Join-Path $functionsPath '_readSolutionZipManifest.ps1')
    . (Join-Path $functionsPath 'New-DataverseDeploymentSettingsTemplate.ps1')

    # sut
    . $PSCommandPath.Replace('.Tests.ps1', '.ps1')
    $templateTask = $script:tasks['createDeploymentSettingsTemplate']
    $templateAction = $templateTask.Jobs | Where-Object { $_ -is [scriptblock] }
    $manifestTask = $script:tasks['writeSolutionManifest']
    $manifestAction = $manifestTask.Jobs | Where-Object { $_ -is [scriptblock] }

    Add-Type -AssemblyName System.IO.Compression.FileSystem

    # Creates a solution zip file, as packSolutions would, and returns the package that packSolutions records
    function New-TestPackage {
        param (
            [string] $Name = 'MySolution',
            [string] $UniqueName = $Name,
            [string] $Version = '1.2.3.45',
            [string] $PackageType = 'Unmanaged',
            [string] $ZipVersion = $Version,
            [string] $ZipManaged = ($PackageType -eq 'Managed' ? '1' : '0')
        )
        $path = Join-Path $PackagesDir 'powerplatform' $Name ('{0}_{1}_{2}.zip' -f $Name, $Version, $PackageType)
        New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
        Remove-Item -LiteralPath $path -ErrorAction Ignore
        $zip = [IO.Compression.ZipFile]::Open($path, [IO.Compression.ZipArchiveMode]::Create)
        try {
            $writer = [IO.StreamWriter]::new($zip.CreateEntry('solution.xml').Open())
            $writer.Write("<ImportExportXml><SolutionManifest><UniqueName>$UniqueName</UniqueName><Version>$ZipVersion</Version><Managed>$ZipManaged</Managed></SolutionManifest></ImportExportXml>")
            $writer.Dispose()
        }
        finally {
            $zip.Dispose()
        }
        @{ Name = $Name; Version = $Version; PackageType = $PackageType; Path = $path }
    }

    function Read-Manifest {
        param ([string] $Name = 'MySolution')
        Get-Content -Raw (Join-Path $PackagesDir 'powerplatform' $Name 'manifest.json') | ConvertFrom-Json -AsHashtable
    }
}

Describe 'createDeploymentSettingsTemplate' {

    BeforeEach {
        $PackagesDir = Join-Path $TestDrive ([guid]::NewGuid())
        $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' })
        $SkipDeploymentSettingsTemplate = $false
        $SkipSolutionPacking = $false
        $script:PowerPlatformSolutionPackages = @(New-TestPackage)
        $script:PowerPlatformDeploymentSettingsTemplates = $null

        # Stand-in for 'pac solution create-settings'
        Mock New-DataverseDeploymentSettingsTemplate {
            Set-Content -Path $OutputPath -Value '{}'
            Get-Item $OutputPath
        }
    }

    Context 'Task definition' {
        It 'should run after PackageCore' {
            $templateTask.After | Should -Be 'PackageCore'
        }

        It 'should run when solutions are configured' {
            & $templateTask.If | Should -BeTrue
        }

        It 'should not run when no solutions are configured' {
            $PowerPlatformSolutions = @()

            & $templateTask.If | Should -BeFalse
        }

        It 'should not run when SkipDeploymentSettingsTemplate is true' {
            $SkipDeploymentSettingsTemplate = $true

            & $templateTask.If | Should -BeFalse
        }

        It 'should not run when SkipSolutionPacking is true' {
            $SkipSolutionPacking = $true

            & $templateTask.If | Should -BeFalse
        }
    }

    Context 'Creating the templates' {
        It 'should create the template next to the zip file, and record it for later tasks' {
            & $templateAction

            $expectedPath = Join-Path $PackagesDir 'powerplatform/MySolution/deploymentSettings.template.json'
            Should -Invoke New-DataverseDeploymentSettingsTemplate -Exactly -Times 1 -ParameterFilter {
                $SolutionZipPath -eq $script:PowerPlatformSolutionPackages[0].Path -and $OutputPath -eq $expectedPath
            }
            $script:PowerPlatformDeploymentSettingsTemplates['MySolution'] | Should -Be $expectedPath
        }

        It 'should create one template for each solution, from the unmanaged zip when there is one' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage -PackageType Managed
                New-TestPackage -PackageType Unmanaged
                New-TestPackage -Name 'Other' -PackageType Managed
            )

            & $templateAction

            Should -Invoke New-DataverseDeploymentSettingsTemplate -Exactly -Times 2
            Should -Invoke New-DataverseDeploymentSettingsTemplate -Exactly -Times 1 -ParameterFilter { $SolutionZipPath -like '*MySolution_1.2.3.45_Unmanaged.zip' }
            Should -Invoke New-DataverseDeploymentSettingsTemplate -Exactly -Times 1 -ParameterFilter { $SolutionZipPath -like '*Other_1.2.3.45_Managed.zip' }
        }

        It 'should warn, and create nothing, when no solutions were packed' {
            $script:PowerPlatformSolutionPackages = $null
            Mock Write-Warning {}

            & $templateAction

            Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like "*No solutions were packed*" }
            Should -Invoke New-DataverseDeploymentSettingsTemplate -Exactly -Times 0
            $script:PowerPlatformDeploymentSettingsTemplates.Count | Should -Be 0
        }
    }
}

Describe 'writeSolutionManifest' {

    BeforeEach {
        $PackagesDir = Join-Path $TestDrive ([guid]::NewGuid())
        $PowerPlatformSolutions = @(@{ Name = 'MySolution'; SourcePath = 'solutions/MySolution' })
        $SkipSolutionManifest = $false
        $SkipSolutionPacking = $false
        $script:PowerPlatformSolutionPackages = @(New-TestPackage)
        $script:PowerPlatformDeploymentSettingsTemplates = @{ MySolution = Join-Path $PackagesDir 'powerplatform/MySolution/deploymentSettings.template.json' }
    }

    Context 'Task definition' {
        It 'should run after PackageCore, and after createDeploymentSettingsTemplate' {
            $manifestTask.After | Should -Be 'PackageCore'
            $manifestTask.Jobs[0] | Should -Be 'createDeploymentSettingsTemplate'
        }

        It 'should run when solutions are configured' {
            & $manifestTask.If | Should -BeTrue
        }

        It 'should not run when no solutions are configured' {
            $PowerPlatformSolutions = @()

            & $manifestTask.If | Should -BeFalse
        }

        It 'should not run when SkipSolutionManifest is true' {
            $SkipSolutionManifest = $true

            & $manifestTask.If | Should -BeFalse
        }

        It 'should not run when SkipSolutionPacking is true' {
            $SkipSolutionPacking = $true

            & $manifestTask.If | Should -BeFalse
        }
    }

    Context 'Writing the manifests' {
        It 'should describe the solution, its zip file and its template, with paths relative to the manifest' {
            & $manifestAction

            $manifest = Read-Manifest
            $manifest.schemaVersion | Should -Be 1
            $manifest.name | Should -Be 'MySolution'
            $manifest.uniqueName | Should -Be 'MySolution'
            $manifest.version | Should -Be '1.2.3.45'
            $manifest.packages.Count | Should -Be 1
            $manifest.packages[0].packageType | Should -Be 'Unmanaged'
            $manifest.packages[0].path | Should -Be 'MySolution_1.2.3.45_Unmanaged.zip'
            $manifest.deploymentSettingsTemplate | Should -Be 'deploymentSettings.template.json'
        }

        It 'should record the unique name from the zip file, when it differs from the configured name' {
            $script:PowerPlatformSolutionPackages = @(New-TestPackage -UniqueName 'zfs_MySolution')

            & $manifestAction

            (Read-Manifest).uniqueName | Should -Be 'zfs_MySolution'
        }

        It 'should list each package type of a solution' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage -PackageType Unmanaged
                New-TestPackage -PackageType Managed
            )

            & $manifestAction

            (Read-Manifest).packages.packageType | Should -Be @('Unmanaged', 'Managed')
        }

        It 'should write a manifest for each solution' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage
                New-TestPackage -Name 'Other' -Version '2.0.0.1'
            )

            & $manifestAction

            (Read-Manifest).version | Should -Be '1.2.3.45'
            $other = Read-Manifest -Name 'Other'
            $other.version | Should -Be '2.0.0.1'
            $other.deploymentSettingsTemplate | Should -BeNullOrEmpty
        }

        It 'should leave out the template when createDeploymentSettingsTemplate did not run' {
            $script:PowerPlatformDeploymentSettingsTemplates = $null

            & $manifestAction

            $manifest = Read-Manifest
            $manifest.Keys | Should -Contain 'deploymentSettingsTemplate'
            $manifest.deploymentSettingsTemplate | Should -BeNullOrEmpty
        }

        It 'should write UTF-8 without a byte order mark' {
            & $manifestAction

            [IO.File]::ReadAllBytes((Join-Path $PackagesDir 'powerplatform/MySolution/manifest.json'))[0] | Should -Be ([byte][char]'{')
        }

        It 'should warn, and write nothing, when no solutions were packed' {
            $script:PowerPlatformSolutionPackages = $null
            Mock Write-Warning {}

            & $manifestAction

            Should -Invoke Write-Warning -Exactly -Times 1 -ParameterFilter { $Message -like "*No solutions were packed*" }
            Join-Path $PackagesDir 'powerplatform/MySolution/manifest.json' | Should -Not -Exist
        }
    }

    Context 'When a zip file does not match what the build packed' {
        It 'should throw when the zip file has a different version' {
            $script:PowerPlatformSolutionPackages = @(New-TestPackage -ZipVersion '1.0')

            { & $manifestAction } | Should -Throw "*has the version 1.0, but the build packed the solution 'MySolution' as 1.2.3.45*"
        }

        It 'should throw when the zip file holds a different package type' {
            $script:PowerPlatformSolutionPackages = @(New-TestPackage -PackageType Managed -ZipManaged '0')

            { & $manifestAction } | Should -Throw "*doesn't hold a managed solution*"
        }

        It 'should accept unique names that differ only in case, as Dataverse does' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage -PackageType Unmanaged -UniqueName 'zfs_MySolution'
                New-TestPackage -PackageType Managed -UniqueName 'ZFS_MySolution'
            )

            { & $manifestAction } | Should -Not -Throw
        }

        It 'should throw when the zip files of a solution have different unique names' {
            $script:PowerPlatformSolutionPackages = @(
                New-TestPackage -PackageType Unmanaged -UniqueName 'First'
                New-TestPackage -PackageType Managed -UniqueName 'Second'
            )

            { & $manifestAction } | Should -Throw "*have different unique names: First, Second*"
        }
    }
}
